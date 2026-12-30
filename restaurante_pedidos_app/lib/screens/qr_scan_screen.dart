import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../config/qr_payload.dart';
import '../state/sesion_provider.dart';
import '../theme/tema.dart';
import 'union_manual_screen.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  bool _procesando = false;
  String? _error;

  Future<void> _alDetectar(BarcodeCapture captura) async {
    if (_procesando) return;
    if (captura.barcodes.isEmpty) return;
    final valor = captura.barcodes.first.rawValue;
    if (valor == null) return;

    final payload = QrPayload.parse(valor);
    if (payload == null) {
      setState(() => _error = 'Código QR no reconocido');
      return;
    }

    setState(() {
      _procesando = true;
      _error = null;
    });

    try {
      final sesion = context.read<SesionProvider>();
      await sesion.unirseDesdeQr(
        apiUrl: payload.apiBaseUrl,
        restaurante: payload.restauranteId,
        mesa: payload.mesaId,
      );
      // Sin navegación: al unirse, la pantalla raíz pasa sola a la carta.
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'No se pudo unir a la mesa: $e';
          _procesando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Bienvenido')),
      body: Stack(
        children: [
          MobileScanner(onDetect: _alDetectar),
          // Marco guía: no recibe toques, solo orienta dónde apuntar.
          Center(
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
            ),
          ),
          Positioned(
            top: 24,
            left: 24,
            right: 24,
            child: Text(
              'Apuntá la cámara al código QR de tu mesa para ver la carta y hacer tu pedido',
              textAlign: TextAlign.center,
              style: tema.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                shadows: const [Shadow(blurRadius: 6, color: Colors.black54)],
              ),
            ),
          ),
          if (_procesando) const Center(child: CircularProgressIndicator()),
          if (_error != null)
            Positioned(
              bottom: 72,
              left: 16,
              right: 16,
              child: Material(
                color: Paleta.cafe,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_error!, style: const TextStyle(color: Colors.white)),
                ),
              ),
            ),
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const UnionManualScreen()),
                ),
                child: const Text('Ingresar datos manualmente (modo prueba)'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
