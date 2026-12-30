String dinero(double valor) => '\$${valor.toStringAsFixed(2)}';

/// "recién", "hace 25 min", "hace 2 h 10 min"
String hace(DateTime desde) {
  final min = DateTime.now().difference(desde).inMinutes;
  if (min < 1) return 'recién';
  if (min < 60) return 'hace $min min';
  final horas = min ~/ 60;
  final resto = min % 60;
  return resto == 0 ? 'hace $horas h' : 'hace $horas h $resto min';
}

String hora(DateTime momento) {
  final h = momento.hour.toString().padLeft(2, '0');
  final m = momento.minute.toString().padLeft(2, '0');
  return '$h:$m';
}
