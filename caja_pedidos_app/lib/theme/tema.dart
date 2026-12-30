import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta de la marca. Para adaptar la app a otro restaurante (o cuando
/// exista su identidad visual) alcanza con cambiar estos valores: todo lo
/// demás sale de acá.
class Paleta {
  static const terracota = Color(0xFFB4532A); // principal: botones y precios
  static const oliva = Color(0xFF66713A); // secundario: pedido en preparación
  static const mostaza = Color(0xFFC98B1F); // acento: lo que se puede modificar
  static const crema = Color(0xFFFBF5EC); // fondo
  static const cafe = Color(0xFF3B2A20); // texto
  static const cafeSuave = Color(0xFF6B5A4E); // texto secundario
  static const arena = Color(0xFFF1E6D3); // superficies suaves
  static const bordeArena = Color(0xFFE2D3BA); // bordes y divisores
  static const mostazaSuave = Color(0xFFFBEFD3); // fondo de lo modificable
  static const olivaSuave = Color(0xFFE9EDD9); // fondo de lo en preparación
  static const alerta = Color(0xFFA33A2A); // mesas con dificultades
  static const alertaSuave = Color(0xFFF8E1DC); // fondo de las alertas
}

/// Aplica una fuente de Google a cada estilo del TextTheme.
///
/// google_fonts trae helpers como nunitoTextTheme(), pero la versión nueva
/// del paquete devuelve el TextTheme del paquete material_ui, que Dart
/// considera un tipo distinto al de este proyecto. Por eso se arma a mano:
/// los estilos (TextStyle) sí son el mismo tipo en los dos lados.
TextTheme _conFuente(
  TextTheme base,
  TextStyle Function({TextStyle? textStyle}) fuente,
) {
  TextStyle? aplicar(TextStyle? estilo) =>
      estilo == null ? null : fuente(textStyle: estilo);

  return base.copyWith(
    displayLarge: aplicar(base.displayLarge),
    displayMedium: aplicar(base.displayMedium),
    displaySmall: aplicar(base.displaySmall),
    headlineLarge: aplicar(base.headlineLarge),
    headlineMedium: aplicar(base.headlineMedium),
    headlineSmall: aplicar(base.headlineSmall),
    titleLarge: aplicar(base.titleLarge),
    titleMedium: aplicar(base.titleMedium),
    titleSmall: aplicar(base.titleSmall),
    bodyLarge: aplicar(base.bodyLarge),
    bodyMedium: aplicar(base.bodyMedium),
    bodySmall: aplicar(base.bodySmall),
    labelLarge: aplicar(base.labelLarge),
    labelMedium: aplicar(base.labelMedium),
    labelSmall: aplicar(base.labelSmall),
  );
}

ThemeData construirTema() {
  final esquema = ColorScheme.fromSeed(
    seedColor: Paleta.terracota,
    brightness: Brightness.light,
  ).copyWith(
    primary: Paleta.terracota,
    onPrimary: Colors.white,
    secondary: Paleta.oliva,
    onSecondary: Colors.white,
    tertiary: Paleta.mostaza,
    secondaryContainer: Paleta.arena,
    onSecondaryContainer: Paleta.cafe,
    surface: Paleta.crema,
    onSurface: Paleta.cafe,
    outlineVariant: Paleta.bordeArena,
  );

  // Títulos en una tipografía con serifa (Lora) y el resto en una redondeada
  // y cálida (Nunito). Se descargan la primera vez que se usan.
  final base = ThemeData(colorScheme: esquema, useMaterial3: true).textTheme;
  final cuerpo = _conFuente(base, GoogleFonts.nunito).apply(
    bodyColor: Paleta.cafe,
    displayColor: Paleta.cafe,
  );
  final textTheme = cuerpo.copyWith(
    headlineSmall: GoogleFonts.lora(
      textStyle: cuerpo.headlineSmall,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: GoogleFonts.lora(
      textStyle: cuerpo.titleLarge,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: GoogleFonts.lora(
      textStyle: cuerpo.titleMedium,
      fontWeight: FontWeight.w700,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    // Transparente: el color de fondo y la marca de agua los pone el widget
    // Fondo (ver fondo.dart), una sola vez, detrás de todas las pantallas.
    scaffoldBackgroundColor: Colors.transparent,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Paleta.cafe,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      titleTextStyle: textTheme.titleLarge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Paleta.arena,
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Paleta.cafe,
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Paleta.crema,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: Paleta.bordeArena),
  );
}
