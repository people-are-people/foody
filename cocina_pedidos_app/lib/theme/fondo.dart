import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

/// Configuración de la marca de agua. Para ajustarla alcanza con cambiar
/// estos valores: el resto de la app no necesita tocarse.
class ConfigFondo {
  /// Dónde está la imagen dentro del proyecto (ver pubspec.yaml: assets).
  static const ruta = 'assets/images/fondo.jpeg';

  /// 0 = invisible, 1 = opaca. Para una marca de agua, entre 0.05 y 0.15.
  static const opacidad = 0.80;

  /// Ancho de la imagen como fracción del ancho de la pantalla (0.6 = 60%).
  static const anchoRelativo = 0.6;

  /// BoxFit.contain muestra la imagen entera. Con anchoRelativo = 1.0 y
  /// BoxFit.cover, en cambio, la imagen cubre toda la pantalla.
  static const ajuste = BoxFit.contain;
}

/// Pinta el color de fondo de la app y, encima, la imagen muy tenue. Va una
/// sola vez, en MaterialApp.builder, y queda detrás de todas las pantallas:
/// por eso el tema deja el fondo de los Scaffold transparente.
class Fondo extends StatelessWidget {
  final Widget child;

  const Fondo({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    // El color base es el de superficie del tema, así sirve igual en las tres
    // apps sin depender de su paleta.
    final colorBase = Theme.of(context).colorScheme.surface;

    return Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colorBase),
        Center(
          child: IgnorePointer(
            child: Opacity(
              opacity: ConfigFondo.opacidad,
              child: FractionallySizedBox(
                widthFactor: ConfigFondo.anchoRelativo,
                child: Image.asset(
                  ConfigFondo.ruta,
                  fit: ConfigFondo.ajuste,
                  // Si falta el archivo, la app sigue funcionando sin la
                  // marca de agua en lugar de mostrar un error.
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint('No se pudo cargar la marca de agua (${ConfigFondo.ruta}): $error');
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
