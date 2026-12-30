import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/cuenta_caja.dart';
import '../state/caja_provider.dart';
import '../theme/tema.dart';
import '../util/formato.dart';

/// Lo que caja necesita para una mesa: qué pidió, cuánto cobrar y las
/// acciones (cancelar un pedido, cerrar la cuenta).
class DetalleCuenta extends StatelessWidget {
  final CuentaCaja cuenta;

  const DetalleCuenta({super.key, required this.cuenta});

  Future<void> _cerrar(BuildContext context) async {
    final caja = context.read<CajaProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final colorError = Theme.of(context).colorScheme.error;
    final sinTerminar = cuenta.pedidosSinTerminar;
    final textoSinTerminar = sinTerminar == 1
        ? 'Ojo: hay 1 pedido que cocina todavía no marcó como listo.'
        : 'Ojo: hay $sinTerminar pedidos que cocina todavía no marcó como listos.';

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Cerrar la cuenta de ${cuenta.mesa}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total a cobrar: ${dinero(cuenta.total)}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text('La mesa queda libre para el próximo cliente.'),
            if (sinTerminar > 0) ...[
              const SizedBox(height: 8),
              Text(textoSinTerminar, style: TextStyle(color: colorError)),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cerrar cuenta'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    final ok = await caja.cerrarCuenta(cuenta.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Cuenta de ${cuenta.mesa} cerrada' : (caja.aviso ?? 'No se pudo cerrar la cuenta'),
        ),
      ),
    );
  }

  Future<void> _cancelar(BuildContext context, PedidoCaja pedido) async {
    final caja = context.read<CajaProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final colorError = Theme.of(context).colorScheme.error;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Cancelar el pedido de las ${hora(pedido.creadoEn)}?'),
        content: const Text(
          'Cocina lo saca de su tablero y el cliente lo ve cancelado. No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Volver'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: colorError),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, cancelar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;

    final ok = await caja.cancelarPedido(pedido.id);
    messenger.showSnackBar(
      SnackBar(
        content: Text(ok ? 'Pedido cancelado' : (caja.aviso ?? 'No se pudo cancelar el pedido')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(cuenta.mesa, style: tema.textTheme.headlineSmall),
          const SizedBox(height: 2),
          Text(
            'Abierta ${hace(cuenta.abiertaEn)}',
            style: tema.textTheme.bodyMedium?.copyWith(color: Paleta.cafeSuave),
          ),
          if (cuenta.mesaConDificultades) ...[
            const SizedBox(height: 12),
            _AvisoDificultades(cuenta: cuenta),
          ],
          const SizedBox(height: 12),
          if (cuenta.pedidos.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('Esta cuenta todavía no tiene pedidos.'),
            ),
          for (final pedido in cuenta.pedidos)
            _TarjetaPedido(pedido: pedido, onCancelar: () => _cancelar(context, pedido)),
          const Divider(height: 32),
          Row(
            children: [
              Expanded(child: Text('Total a cobrar', style: tema.textTheme.titleLarge)),
              Text(
                dinero(cuenta.total),
                style: tema.textTheme.headlineSmall?.copyWith(color: tema.colorScheme.primary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.point_of_sale),
              label: const Text('Cerrar cuenta'),
              onPressed: () => _cerrar(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoDificultades extends StatelessWidget {
  final CuentaCaja cuenta;

  const _AvisoDificultades({required this.cuenta});

  @override
  Widget build(BuildContext context) {
    final cancelaciones = cuenta.cancelacionesCliente;
    final texto = cuenta.cancelacionesAgotadas
        ? 'Esta mesa canceló $cancelaciones pedidos y ya no puede cancelar por su cuenta. '
            'Si hace falta cancelar un pedido, hacelo desde acá.'
        : 'Esta mesa canceló $cancelaciones pedidos.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Paleta.alertaSuave,
        border: Border.all(color: Paleta.alerta),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded, color: Paleta.alerta),
          const SizedBox(width: 10),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}

/// Mostaza = recibido (cocina todavía no lo tomó), oliva = en cocina o listo.
class _TarjetaPedido extends StatelessWidget {
  final PedidoCaja pedido;
  final VoidCallback onCancelar;

  const _TarjetaPedido({required this.pedido, required this.onCancelar});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final recibido = pedido.estado == 'recibido';

    final Color fondo = recibido ? Paleta.mostazaSuave : Paleta.olivaSuave;
    final Color borde = recibido ? Paleta.mostaza : Paleta.oliva;
    final String estadoTexto;
    if (pedido.estado == 'recibido') {
      estadoTexto = 'Recibido';
    } else if (pedido.estado == 'en_preparacion') {
      estadoTexto = 'En preparación';
    } else {
      estadoTexto = 'Listo';
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      elevation: 0,
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borde),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pedido de las ${hora(pedido.creadoEn)}',
                    style: tema.textTheme.titleMedium,
                  ),
                ),
                Text(
                  estadoTexto,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in pedido.items) ...[
              Row(
                children: [
                  Expanded(child: Text('${item.cantidad}× ${item.nombre}')),
                  Text(dinero(item.subtotal)),
                ],
              ),
              if (item.notas != null)
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 2),
                  child: Text(
                    item.notas!,
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: Paleta.cafeSuave,
                    ),
                  ),
                ),
            ],
            const Divider(height: 20),
            Row(
              children: [
                Expanded(
                  child: pedido.sePuedeCancelar
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            icon: const Icon(Icons.cancel_outlined, size: 18),
                            label: const Text('Cancelar pedido'),
                            style: TextButton.styleFrom(
                              foregroundColor: tema.colorScheme.error,
                            ),
                            onPressed: onCancelar,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Text(
                  dinero(pedido.total),
                  style: tema.textTheme.titleMedium,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
