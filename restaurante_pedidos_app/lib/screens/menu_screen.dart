import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/menu_item.dart';
import '../models/pedido_cliente.dart';
import '../state/sesion_provider.dart';
import '../theme/tema.dart';
import 'carrito_sheet.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<SesionProvider>();
    final pedidos = sesion.pedidos.values.toList();
    final editando = sesion.editando;
    final etiquetaBoton = editando ? 'Revisar cambios' : 'Ver pedido';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          editando ? 'Editando Pedido ${sesion.numeroPedidoEditando ?? ''}' : 'Nuestra carta',
        ),
        backgroundColor: editando ? Paleta.mostazaSuave : null,
        leading: editando
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cancelar edición',
                onPressed: sesion.cancelarEdicion,
              )
            : null,
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (!sesion.esDueno)
            const _Aviso(
              color: Paleta.arena,
              icono: Icons.visibility_outlined,
              texto:
                  'Alguien de tu mesa ya está pidiendo. Podés ver la carta, pero no enviar pedidos.',
            ),
          if (sesion.aviso != null)
            _Aviso(
              color: Paleta.olivaSuave,
              icono: Icons.info_outline,
              texto: sesion.aviso!,
              onCerrar: sesion.limpiarAviso,
            ),
          if (editando)
            const _Aviso(
              color: Paleta.mostazaSuave,
              icono: Icons.edit_outlined,
              texto: 'Modificá los platos con + y −. Cuando termines, tocá "Revisar cambios".',
            )
          else if (sesion.esDueno && pedidos.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text('Tocá + para agregar platos a tu pedido.'),
            ),
          if (!editando && pedidos.isNotEmpty) ...[
            const _Titulo('Pedidos de la mesa'),
            for (var i = 0; i < pedidos.length; i++)
              _PedidoCard(numero: i + 1, pedido: pedidos[i], puedeEditar: sesion.esDueno),
          ],
          const _Titulo('Carta'),
          if (sesion.menu.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No hay platos disponibles todavía'),
            ),
          for (final item in sesion.menu) _PlatoCard(item: item),
        ],
      ),
      bottomNavigationBar: (sesion.esDueno && (sesion.carrito.isNotEmpty || editando))
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  icon: Icon(editando ? Icons.edit : Icons.shopping_basket_outlined),
                  label: Text(
                    '$etiquetaBoton · ${sesion.cantidadTotal} · \$${sesion.totalCarrito.toStringAsFixed(2)}',
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const CarritoSheet(),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _Titulo extends StatelessWidget {
  final String texto;

  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
      child: Text(texto, style: Theme.of(context).textTheme.titleLarge),
    );
  }
}

class _Aviso extends StatelessWidget {
  final Color color;
  final IconData icono;
  final String texto;
  final VoidCallback? onCerrar;

  const _Aviso({
    required this.color,
    required this.icono,
    required this.texto,
    this.onCerrar,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icono, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(texto)),
          if (onCerrar != null)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              visualDensity: VisualDensity.compact,
              onPressed: onCerrar,
            ),
        ],
      ),
    );
  }
}

/// Mostaza + ícono de edición = se puede modificar o cancelar (recibido).
/// Oliva + candado = ya está en cocina, no se puede tocar.
/// Arena + tachado = cancelado.
class _PedidoCard extends StatelessWidget {
  final int numero;
  final PedidoCliente pedido;
  final bool puedeEditar;

  const _PedidoCard({
    required this.numero,
    required this.pedido,
    required this.puedeEditar,
  });

  Future<void> _confirmarCancelacion(BuildContext context) async {
    final sesion = context.read<SesionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final colorError = Theme.of(context).colorScheme.error;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Cancelar el Pedido $numero?'),
        content: const Text('Cocina no lo va a preparar. Esta acción no se puede deshacer.'),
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

    final ok = await sesion.cancelarPedido(pedido.id);
    // Si la cuenta ya se había cerrado, la app pasó a la pantalla de
    // agradecimiento: no tiene sentido mostrar un aviso de error encima.
    if (sesion.cuentaCerrada) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Pedido cancelado' : (sesion.aviso ?? sesion.error ?? 'No se pudo cancelar'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cancelado = pedido.estado == 'cancelado';
    final editable = pedido.estado == 'recibido';
    final accionable = editable && puedeEditar;
    final resumen = pedido.items.map((i) => '${i.cantidad}× ${i.nombre}').join(', ');

    final Color fondo;
    final Color borde;
    final Color acento;
    final IconData icono;
    final String estadoTexto;
    if (cancelado) {
      fondo = Paleta.arena;
      borde = Paleta.bordeArena;
      acento = Paleta.cafeSuave;
      icono = Icons.cancel_outlined;
      estadoTexto = 'Cancelado';
    } else if (editable) {
      fondo = Paleta.mostazaSuave;
      borde = Paleta.mostaza;
      acento = Paleta.cafe;
      icono = Icons.edit_note;
      estadoTexto = 'Recibido · se puede modificar o cancelar';
    } else {
      fondo = Paleta.olivaSuave;
      borde = Paleta.oliva;
      acento = Paleta.oliva;
      icono = Icons.restaurant;
      estadoTexto = 'En preparación · ya no se puede modificar';
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      elevation: 0,
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borde, width: editable ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: accionable ? () => context.read<SesionProvider>().iniciarEdicion(pedido.id) : null,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, color: acento, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Pedido $numero',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            // Un pedido cancelado muestra su importe tachado,
                            // para dejar claro que no se cobra.
                            Text(
                              '\$${pedido.total.toStringAsFixed(2)}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    color: cancelado
                                        ? Paleta.cafeSuave
                                        : Theme.of(context).colorScheme.primary,
                                    decoration: cancelado ? TextDecoration.lineThrough : null,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          resumen,
                          style: TextStyle(
                            decoration: cancelado ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          estadoTexto,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  if (!editable && !cancelado) Icon(Icons.lock_outline, color: acento),
                ],
              ),
              if (accionable) ...[
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Cancelar pedido'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: () => _confirmarCancelacion(context),
                    ),
                    FilledButton.tonalIcon(
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Modificar'),
                      onPressed: () => context.read<SesionProvider>().iniciarEdicion(pedido.id),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlatoCard extends StatelessWidget {
  final MenuItem item;

  const _PlatoCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<SesionProvider>();
    final tema = Theme.of(context);
    final cantidad = sesion.cantidadEnCarrito(item.id);
    final seleccionado = cantidad > 0;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: seleccionado ? Paleta.mostazaSuave : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: seleccionado ? Paleta.mostaza : Paleta.bordeArena),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.nombre, style: tema.textTheme.titleMedium),
                if (item.descripcion != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      item.descripcion!,
                      style: tema.textTheme.bodyMedium?.copyWith(color: Paleta.cafeSuave),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  '\$${item.precio.toStringAsFixed(2)}',
                  style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.primary),
                ),
              ],
            ),
          ),
          if (sesion.esDueno)
            seleccionado
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.outlined(
                        icon: const Icon(Icons.remove),
                        tooltip: 'Quitar uno',
                        onPressed: () => sesion.quitarDelCarrito(item),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text('$cantidad', style: tema.textTheme.titleMedium),
                      ),
                      IconButton.filled(
                        icon: const Icon(Icons.add),
                        tooltip: 'Agregar uno',
                        onPressed: () => sesion.agregarAlCarrito(item),
                      ),
                    ],
                  )
                : IconButton.filledTonal(
                    icon: const Icon(Icons.add),
                    tooltip: 'Agregar a mi pedido',
                    onPressed: () => sesion.agregarAlCarrito(item),
                  ),
        ],
      ),
    );
  }
}
