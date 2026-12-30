import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/cuenta_caja.dart';
import '../state/caja_provider.dart';
import '../theme/tema.dart';
import '../util/formato.dart';
import '../widgets/detalle_cuenta.dart';

/// Pantalla ancha (PC o tablet apaisada): la lista de mesas a la izquierda y
/// el detalle de la elegida a la derecha. Pantalla angosta: solo la lista, y
/// el detalle se abre en otra pantalla.
class TableroScreen extends StatelessWidget {
  const TableroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final caja = context.watch<CajaProvider>();
    final cantidad = caja.cuentas.length;
    final etiquetaMesas = cantidad == 1 ? 'mesa abierta' : 'mesas abiertas';

    return Scaffold(
      appBar: AppBar(
        title: Text('Caja · $cantidad $etiquetaMesas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: () => caja.cerrarSesion(),
          ),
        ],
      ),
      body: Column(
        children: [
          if (caja.sinConexion)
            const _Banner(
              color: Paleta.alertaSuave,
              texto: 'Sin conexión con el servidor: los datos de las mesas pueden estar desactualizados.',
            ),
          if (caja.aviso != null)
            _Banner(
              color: Paleta.mostazaSuave,
              texto: caja.aviso!,
              onCerrar: caja.limpiarAviso,
            ),
          Expanded(
            child: !caja.inicializado
                ? const Center(child: CircularProgressIndicator())
                : LayoutBuilder(
                    builder: (context, c) {
                      if (c.maxWidth >= 900) {
                        final seleccionada = caja.cuentaSeleccionada;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(width: 380, child: _ListaMesas(abreDetalle: false)),
                            const VerticalDivider(width: 1),
                            Expanded(
                              child: seleccionada == null
                                  ? const _SinSeleccion()
                                  : SingleChildScrollView(
                                      child: DetalleCuenta(cuenta: seleccionada),
                                    ),
                            ),
                          ],
                        );
                      }
                      return const _ListaMesas(abreDetalle: true);
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// El detalle de una mesa como pantalla propia, para pantallas angostas.
class DetalleScreen extends StatefulWidget {
  const DetalleScreen({super.key});

  @override
  State<DetalleScreen> createState() => _DetalleScreenState();
}

class _DetalleScreenState extends State<DetalleScreen> {
  bool _saliendo = false;

  @override
  Widget build(BuildContext context) {
    final cuenta = context.watch<CajaProvider>().cuentaSeleccionada;

    // La cuenta se cerró (la cerraste vos o alguien más): se vuelve a la lista.
    if (cuenta == null) {
      if (!_saliendo) {
        _saliendo = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop();
        });
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(title: Text(cuenta.mesa)),
      body: SingleChildScrollView(child: DetalleCuenta(cuenta: cuenta)),
    );
  }
}

class _ListaMesas extends StatelessWidget {
  final bool abreDetalle;

  const _ListaMesas({required this.abreDetalle});

  @override
  Widget build(BuildContext context) {
    final caja = context.watch<CajaProvider>();

    if (caja.cuentas.isEmpty) {
      return const Center(child: Text('No hay mesas abiertas'));
    }

    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      children: [
        for (final cuenta in caja.cuentas)
          _TarjetaMesa(
            cuenta: cuenta,
            seleccionada: cuenta.id == caja.seleccionadaId,
            onTap: () {
              final controlador = context.read<CajaProvider>();
              controlador.seleccionar(cuenta.id);
              if (abreDetalle) {
                Navigator.of(context)
                    .push<void>(MaterialPageRoute(builder: (_) => const DetalleScreen()))
                    .then((_) => controlador.deseleccionar());
              }
            },
          ),
      ],
    );
  }
}

class _TarjetaMesa extends StatelessWidget {
  final CuentaCaja cuenta;
  final bool seleccionada;
  final VoidCallback onTap;

  const _TarjetaMesa({
    required this.cuenta,
    required this.seleccionada,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final pedidos = cuenta.pedidos.length;
    final etiquetaPedidos = pedidos == 1 ? 'pedido' : 'pedidos';
    final textoAlerta = cuenta.cancelacionesAgotadas
        ? 'Dificultades · ya no puede cancelar'
        : 'Dificultades · ${cuenta.cancelacionesCliente} cancelaciones';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      elevation: 0,
      color: seleccionada ? Paleta.mostazaSuave : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: seleccionada ? Paleta.mostaza : Paleta.bordeArena,
          width: seleccionada ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(cuenta.mesa, style: tema.textTheme.titleMedium)),
                  Text(
                    dinero(cuenta.total),
                    style: tema.textTheme.titleMedium?.copyWith(color: tema.colorScheme.primary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '$pedidos $etiquetaPedidos · abierta ${hace(cuenta.abiertaEn)}',
                style: tema.textTheme.bodyMedium?.copyWith(color: Paleta.cafeSuave),
              ),
              if (cuenta.mesaConDificultades)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Paleta.alertaSuave,
                      border: Border.all(color: Paleta.alerta),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.warning_amber_rounded, size: 16, color: Paleta.alerta),
                        const SizedBox(width: 6),
                        Text(
                          textoAlerta,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Paleta.alerta,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SinSeleccion extends StatelessWidget {
  const _SinSeleccion();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.table_restaurant_outlined, size: 64, color: Paleta.bordeArena),
          SizedBox(height: 12),
          Text('Elegí una mesa para ver su cuenta'),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final String texto;
  final VoidCallback? onCerrar;

  const _Banner({required this.color, required this.texto, this.onCerrar});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(texto)),
          if (onCerrar != null)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              onPressed: onCerrar,
            ),
        ],
      ),
    );
  }
}
