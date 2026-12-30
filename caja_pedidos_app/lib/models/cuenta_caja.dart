class ItemCaja {
  final int cantidad;
  final String nombre;
  final String? notas;
  final double precioUnitario;

  ItemCaja({
    required this.cantidad,
    required this.nombre,
    this.notas,
    required this.precioUnitario,
  });

  double get subtotal => cantidad * precioUnitario;

  factory ItemCaja.fromJson(Map<String, dynamic> json) {
    // El listado de cuentas no trae el nombre del plato (solo el detalle de
    // una cuenta); si falta, se muestra un nombre genérico.
    final menuItem = json['menuItem'] as Map<String, dynamic>?;
    final notas = json['notas'] as String?;
    return ItemCaja(
      cantidad: json['cantidad'] as int,
      nombre: (menuItem?['nombre'] as String?) ?? 'Plato',
      notas: (notas == null || notas.trim().isEmpty) ? null : notas.trim(),
      // El backend manda los importes como texto ("12.50").
      precioUnitario: double.parse(json['precioUnitario'].toString()),
    );
  }
}

class PedidoCaja {
  final String id;
  final String estado; // recibido | en_preparacion | listo
  final DateTime creadoEn;
  final List<ItemCaja> items;

  PedidoCaja({
    required this.id,
    required this.estado,
    required this.creadoEn,
    required this.items,
  });

  double get total => items.fold<double>(0, (suma, i) => suma + i.subtotal);

  /// Caja puede cancelar un pedido mientras no esté terminado.
  bool get sePuedeCancelar => estado == 'recibido' || estado == 'en_preparacion';

  factory PedidoCaja.fromJson(Map<String, dynamic> json) {
    final items = json['items'] as List<dynamic>;
    return PedidoCaja(
      id: json['id'] as String,
      estado: json['estado'] as String,
      creadoEn: DateTime.parse(json['creadoEn'] as String).toLocal(),
      items: items.map((e) => ItemCaja.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

class CuentaCaja {
  final String id;
  final String mesaId;
  final String mesa; // etiqueta, ej: "Mesa 7"
  final DateTime abiertaEn;
  final List<PedidoCaja> pedidos; // sin los cancelados
  final int cancelacionesCliente;
  final bool mesaConDificultades;
  final bool cancelacionesAgotadas;

  CuentaCaja({
    required this.id,
    required this.mesaId,
    required this.mesa,
    required this.abiertaEn,
    required this.pedidos,
    required this.cancelacionesCliente,
    required this.mesaConDificultades,
    required this.cancelacionesAgotadas,
  });

  /// El total no se guarda en la base: se calcula sumando los platos de los
  /// pedidos que no están cancelados.
  double get total => pedidos.fold<double>(0, (suma, p) => suma + p.total);

  int get pedidosSinTerminar => pedidos.where((p) => p.sePuedeCancelar).length;

  factory CuentaCaja.fromJson(Map<String, dynamic> json) {
    final mesa = json['mesa'] as Map<String, dynamic>;
    final pedidos = json['pedidos'] as List<dynamic>;
    return CuentaCaja(
      id: json['id'] as String,
      mesaId: json['mesaId'] as String,
      mesa: mesa['etiqueta'] as String,
      abiertaEn: DateTime.parse(json['abiertaEn'] as String).toLocal(),
      pedidos: pedidos.map((e) => PedidoCaja.fromJson(e as Map<String, dynamic>)).toList(),
      cancelacionesCliente: json['cancelacionesCliente'] as int,
      mesaConDificultades: json['mesaConDificultades'] as bool,
      cancelacionesAgotadas: json['cancelacionesAgotadas'] as bool,
    );
  }
}
