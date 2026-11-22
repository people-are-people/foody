import 'dotenv/config';
import { z } from 'zod';

const envSchema = z.object({
  DATABASE_URL: z.string().min(1),
  PORT: z.coerce.number().default(3000),
  RESTAURANTE_ID: z.string().uuid('RESTAURANTE_ID tiene que ser el UUID del restaurante'),
  JWT_SECRET: z
    .string()
    .min(16, 'Necesita al menos 16 caracteres para firmar los tokens de staff'),
  // Orígenes web permitidos, separados por coma (ej: https://mi-app.com).
  // Opcional: sin definir, se acepta cualquier origen (útil mientras se prueba).
  CORS_ORIGINS: z.string().optional(),
});

export const env = envSchema.parse(process.env);