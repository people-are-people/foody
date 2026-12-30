// Límites anti-spam. Para ajustarlos alcanza con cambiar estos valores.
export const LIMITES = {
  // Después de este cantidad de pedidos dentro de la ventana, hay que esperar
  // a que pase la ventana completa desde el último. Los cancelados también
  // cuentan, para que cancelar y volver a pedir no sirva para esquivarlo.
  PEDIDOS_POR_VENTANA: 2,
  VENTANA_MS: 5 * 60 * 1000, // 5 minutos

  // Cancelaciones que puede hacer el cliente en una misma cuenta. Pasado ese
  // tope, el pedido lo cancela el personal desde caja.
  MAX_CANCELACIONES_CLIENTE: 3,

  // Desde cuántas cancelaciones del cliente caja ve la cuenta marcada como
  // "mesa con dificultades".
  CANCELACIONES_PARA_ALERTA: 2,

  // Tamaño máximo de un pedido.
  MAX_CANTIDAD_POR_PLATO: 20,
  MAX_PLATOS_DISTINTOS: 30,
  MAX_LARGO_NOTAS: 200,
} as const;
