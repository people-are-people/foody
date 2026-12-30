import type { Prisma } from '@prisma/client';
import { LIMITES } from '../config/limites.js';

type Tx = Prisma.TransactionClient;
// Sirve tanto para una transacción como para el cliente normal de Prisma.
type DbEventos = Pick<Tx, 'evento'>;

/// Bloquea la fila de la cuenta hasta que termine la transacción. Así, dos
/// pedidos (o dos cancelaciones) simultáneos de la misma mesa se atienden de
/// a uno y no pueden pasar la revisión de los límites "a la vez".
export async function bloquearCuenta(tx: Tx, cuentaId: string): Promise<void> {
  await tx.$queryRaw`SELECT id FROM cuentas WHERE id = ${cuentaId} FOR UPDATE`;
}

/// Segundos que faltan para que la cuenta pueda hacer otro pedido, o 0 si ya
/// puede. Regla: si ya hubo PEDIDOS_POR_VENTANA pedidos dentro de la ventana,
/// hay que esperar a que pase la ventana completa contada desde el último.
/// No se filtra por estado: los pedidos cancelados también cuentan.
export async function segundosDeEspera(tx: Tx, cuentaId: string): Promise<number> {
  const n = LIMITES.PEDIDOS_POR_VENTANA;
  const recientes = await tx.pedido.findMany({
    where: { cuentaId },
    orderBy: { creadoEn: 'desc' },
    take: n,
    select: { creadoEn: true },
  });
  if (recientes.length < n) return 0;

  const ahora = Date.now();
  const elMasViejo = recientes[recientes.length - 1].creadoEn.getTime();
  if (ahora - elMasViejo >= LIMITES.VENTANA_MS) return 0;

  const libreEn = recientes[0].creadoEn.getTime() + LIMITES.VENTANA_MS;
  return Math.max(1, Math.ceil((libreEn - ahora) / 1000));
}

/// "3 min 20 s", "45 s", "2 min"
export function textoDeEspera(segundos: number): string {
  const min = Math.floor(segundos / 60);
  const seg = segundos % 60;
  if (min === 0) return `${seg} s`;
  return seg === 0 ? `${min} min` : `${min} min ${seg} s`;
}

/// Cuántos pedidos canceló el CLIENTE en la cuenta. Las cancelaciones que hace
/// el personal desde caja quedan registradas con por: "caja" y no cuentan.
export function contarCancelacionesCliente(db: DbEventos, cuentaId: string): Promise<number> {
  return db.evento.count({
    where: {
      cuentaId,
      tipo: 'pedido_cancelado',
      payload: { path: ['por'], equals: 'cliente' },
    },
  });
}

/// Lo que caja necesita para marcar una cuenta.
export function resumenDeCancelaciones(cancelaciones: number) {
  return {
    cancelacionesCliente: cancelaciones,
    mesaConDificultades: cancelaciones >= LIMITES.CANCELACIONES_PARA_ALERTA,
    cancelacionesAgotadas: cancelaciones >= LIMITES.MAX_CANCELACIONES_CLIENTE,
  };
}
