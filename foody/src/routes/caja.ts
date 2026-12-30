import type { Prisma } from '@prisma/client';
import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { contarCancelacionesCliente, resumenDeCancelaciones } from '../lib/antispam.js';
import { requireRol } from '../lib/auth.js';
import { firmarTokenStaff } from '../lib/jwt.js';
import { verificarPin } from '../lib/pins.js';
import { registrarRenovacion } from '../lib/renovar.js';

const restauranteParamsSchema = z.object({ restauranteId: z.string().uuid() });
const cuentaParamsSchema = z.object({
  restauranteId: z.string().uuid(),
  cuentaId: z.string().uuid(),
});
const mesaParamsSchema = z.object({
  restauranteId: z.string().uuid(),
  mesaId: z.string().uuid(),
});
const pedidoParamsSchema = z.object({
  restauranteId: z.string().uuid(),
  pedidoId: z.string().uuid(),
});
const loginBodySchema = z.object({ usuario: z.string().min(1), pin: z.string().min(1) });

class NoSePuedeCancelar extends Error {}

// Campos de la cuenta que se pueden mostrar. A propósito NO incluye
// duenioToken: con ese token se puede pedir en nombre del cliente, así
// que no tiene que salir de ninguna ruta, ni siquiera para el staff.
const cuentaSinToken = {
  id: true,
  restauranteId: true,
  mesaId: true,
  estado: true,
  abiertaEn: true,
  cerradaEn: true,
} as const;

// Única forma de cerrar una cuenta: el cierre y su evento van en la misma
// transacción. Devuelve false si la cuenta ya no estaba abierta (candado:
// si caja la cerró en el mismo instante, no se genera un segundo evento).
async function cerrarCuenta(
  tx: Prisma.TransactionClient,
  restauranteId: string,
  cuentaId: string,
): Promise<boolean> {
  const cierre = await tx.cuenta.updateMany({
    where: { id: cuentaId, estado: 'abierta' },
    data: { estado: 'cerrada', cerradaEn: new Date() },
  });
  if (cierre.count === 0) return false;

  await tx.evento.create({
    data: {
      restauranteId,
      cuentaId,
      tipo: 'cuenta_cerrada',
      // Acá se va a sumar el detalle para facturación una vez que
      // se defina ese formato — tema que quedó pendiente.
      payload: { cuenta_id: cuentaId },
    },
  });
  return true;
}

export default async function cajaRoutes(app: FastifyInstance) {
  const soloCaja = requireRol('caja');
  registrarRenovacion(app, 'caja');

  app.post('/restaurantes/:restauranteId/caja/login', async (request, reply) => {
    const { restauranteId } = restauranteParamsSchema.parse(request.params);
    const { usuario, pin } = loginBodySchema.parse(request.body);

    const staff = await app.prisma.staffCaja.findFirst({
      where: { restauranteId, usuario, rol: 'caja' },
    });
    if (!staff || !verificarPin(pin, staff.pinHash)) {
      return reply.code(401).send({ error: 'usuario o PIN incorrecto' });
    }

    const token = firmarTokenStaff({ staffId: staff.id, restauranteId, rol: staff.rol });
    return reply.send({ token });
  });

  // Cada cuenta trae cuántas veces canceló el cliente y si hay que marcarla
  // como "mesa con dificultades" (ver src/config/limites.ts).
  app.get(
    '/restaurantes/:restauranteId/caja/cuentas-abiertas',
    { preHandler: soloCaja },
    async (request) => {
      const { restauranteId } = restauranteParamsSchema.parse(request.params);
      const cuentas = await app.prisma.cuenta.findMany({
        where: { restauranteId, estado: 'abierta' },
        select: {
          ...cuentaSinToken,
          mesa: true,
          pedidos: {
            where: { estado: { not: 'cancelado' } },
            include: { items: true },
          },
        },
      });

      // Las cancelaciones de todas las cuentas, en una sola consulta.
      const grupos = await app.prisma.evento.groupBy({
        by: ['cuentaId'],
        where: {
          cuentaId: { in: cuentas.map((c) => c.id) },
          tipo: 'pedido_cancelado',
          payload: { path: ['por'], equals: 'cliente' },
        },
        _count: { _all: true },
      });
      const porCuenta = new Map<string | null, number>(
        grupos.map((g) => [g.cuentaId, g._count._all] as [string | null, number]),
      );

      return cuentas.map((c) => ({
        ...c,
        ...resumenDeCancelaciones(porCuenta.get(c.id) ?? 0),
      }));
    },
  );

  app.get(
    '/restaurantes/:restauranteId/caja/cuentas/:cuentaId',
    { preHandler: soloCaja },
    async (request, reply) => {
      const { cuentaId } = cuentaParamsSchema.parse(request.params);
      const cuenta = await app.prisma.cuenta.findUnique({
        where: { id: cuentaId },
        select: {
          ...cuentaSinToken,
          mesa: true,
          pedidos: {
            where: { estado: { not: 'cancelado' } },
            include: { items: { include: { menuItem: true } } },
          },
        },
      });
      if (!cuenta) return reply.code(404).send({ error: 'cuenta no encontrada' });

      const cancelaciones = await contarCancelacionesCliente(app.prisma, cuentaId);
      return { ...cuenta, ...resumenDeCancelaciones(cancelaciones) };
    },
  );

  app.post(
    '/restaurantes/:restauranteId/caja/cuentas/:cuentaId/cerrar',
    { preHandler: soloCaja },
    async (request, reply) => {
      const { restauranteId, cuentaId } = cuentaParamsSchema.parse(request.params);

      const cuenta = await app.prisma.cuenta.findFirst({
        where: { id: cuentaId, restauranteId },
        select: { estado: true },
      });
      if (!cuenta) return reply.code(404).send({ error: 'cuenta no encontrada' });
      if (cuenta.estado !== 'abierta') {
        return reply.code(409).send({ error: 'la cuenta ya estaba cerrada' });
      }

      const cerrada = await app.prisma.$transaction((tx) =>
        cerrarCuenta(tx, restauranteId, cuentaId),
      );
      if (!cerrada) {
        return reply.code(409).send({ error: 'la cuenta ya estaba cerrada' });
      }

      return reply.send(
        await app.prisma.cuenta.findUniqueOrThrow({
          where: { id: cuentaId },
          select: cuentaSinToken,
        }),
      );
    },
  );

  app.post(
    '/restaurantes/:restauranteId/caja/mesas/:mesaId/liberar',
    { preHandler: soloCaja },
    async (request, reply) => {
      const { restauranteId, mesaId } = mesaParamsSchema.parse(request.params);

      const liberada = await app.prisma.$transaction(async (tx) => {
        const cuenta = await tx.cuenta.findFirst({
          where: { mesaId, restauranteId, estado: 'abierta' },
          select: { id: true },
        });
        if (!cuenta) return false;
        return cerrarCuenta(tx, restauranteId, cuenta.id);
      });

      if (!liberada) {
        return reply.code(404).send({ error: 'no hay ninguna cuenta abierta en esa mesa' });
      }
      return reply.send({ liberada: true });
    },
  );

  // El personal cancela un pedido: lo usan cuando el cliente ya agotó sus
  // cancelaciones, o cuando el pedido ya está en preparación. No cuenta
  // para el tope ni para la alerta del cliente (queda registrado por: "caja").
  app.post(
    '/restaurantes/:restauranteId/caja/pedidos/:pedidoId/cancelar',
    { preHandler: soloCaja },
    async (request, reply) => {
      const { restauranteId, pedidoId } = pedidoParamsSchema.parse(request.params);

      const pedido = await app.prisma.pedido.findFirst({
        where: { id: pedidoId, restauranteId },
        include: { cuenta: { select: { estado: true } } },
      });
      if (!pedido) return reply.code(404).send({ error: 'pedido no encontrado' });
      if (pedido.cuenta.estado !== 'abierta') {
        return reply.code(409).send({ error: 'la cuenta de este pedido ya está cerrada' });
      }

      try {
        const cancelado = await app.prisma.$transaction(async (tx) => {
          const guardia = await tx.pedido.updateMany({
            where: { id: pedidoId, estado: { in: ['recibido', 'en_preparacion'] } },
            data: { estado: 'cancelado' },
          });
          if (guardia.count === 0) throw new NoSePuedeCancelar();

          await tx.evento.create({
            data: {
              restauranteId,
              cuentaId: pedido.cuentaId,
              tipo: 'pedido_cancelado',
              payload: { pedido_id: pedidoId, por: 'caja' },
            },
          });

          return tx.pedido.findUniqueOrThrow({ where: { id: pedidoId } });
        });
        return reply.send(cancelado);
      } catch (err) {
        if (err instanceof NoSePuedeCancelar) {
          return reply.code(409).send({
            error: 'solo se puede cancelar un pedido que está recibido o en preparación',
          });
        }
        throw err;
      }
    },
  );
}
