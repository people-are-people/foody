import 'dotenv/config';
import { randomBytes } from 'node:crypto';
import { PrismaClient } from '@prisma/client';

const [, , restauranteId, nombre, cantidad = '10'] = process.argv;
const cantidadMesas = Number(cantidad);

if (!restauranteId || !nombre || !Number.isInteger(cantidadMesas) || cantidadMesas < 1) {
  console.error('Uso: npm run restaurante:crear -- <restauranteId> "<nombre>" [cantidadMesas]');
  process.exit(1);
}

const prisma = new PrismaClient();

const existente = await prisma.restaurante.findUnique({ where: { id: restauranteId } });
if (existente) {
  console.error(`Ya existe un restaurante con ese id: ${existente.nombre}`);
  await prisma.$disconnect();
  process.exit(1);
}

await prisma.restaurante.create({
  data: {
    id: restauranteId,
    nombre,
    mesas: {
      create: Array.from({ length: cantidadMesas }, (_, i) => ({
        etiqueta: `Mesa ${i + 1}`,
        qrToken: randomBytes(16).toString('hex'),
      })),
    },
  },
});

const mesas = await prisma.mesa.findMany({ where: { restauranteId } });
mesas.sort((a, b) => a.etiqueta.localeCompare(b.etiqueta, undefined, { numeric: true }));

console.log(`Restaurante "${nombre}" creado con ${mesas.length} mesas:`);
for (const m of mesas) console.log(`  ${m.etiqueta}  ->  ${m.id}`);

await prisma.$disconnect();