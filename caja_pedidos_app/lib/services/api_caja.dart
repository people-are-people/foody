import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/cuenta_caja.dart';

class ApiException implements Exception {
  final String mensaje;
  final int? statusCode;
  ApiException(this.mensaje, [this.statusCode]);

  @override
  String toString() => mensaje;
}

/// baseUrl ya incluye el /api/v1 (ej: http://localhost:3000/api/v1).
class ApiCaja {
  final String baseUrl;
  final String restauranteId;
  String? token;

  ApiCaja({required this.baseUrl, required this.restauranteId, this.token});

  String get _base => '$baseUrl/restaurantes/$restauranteId/caja';

  // Solo Authorization: los POST de caja no llevan body, y el servidor
  // rechaza un POST con Content-Type JSON y el body vacío.
  Map<String, String> get _auth => {'Authorization': 'Bearer $token'};

  String _mensajeDeError(http.Response res, String porDefecto) {
    try {
      final cuerpo = jsonDecode(res.body) as Map<String, dynamic>;
      return cuerpo['error']?.toString() ?? porDefecto;
    } catch (_) {
      return porDefecto;
    }
  }

  void _verificar(http.Response res, String mensaje) {
    if (res.statusCode != 200) {
      throw ApiException(
        _mensajeDeError(res, '$mensaje (${res.statusCode})'),
        res.statusCode,
      );
    }
  }

  Future<String> login(String usuario, String pin) async {
    final res = await http.post(
      Uri.parse('$_base/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'usuario': usuario, 'pin': pin}),
    );
    _verificar(res, 'No se pudo iniciar sesión');
    return (jsonDecode(res.body) as Map<String, dynamic>)['token'] as String;
  }

  /// Cambia el token actual por uno nuevo, sin pedir el PIN.
  Future<String> renovar() async {
    final res = await http.post(Uri.parse('$_base/renovar'), headers: _auth);
    _verificar(res, 'No se pudo renovar la sesión');
    return (jsonDecode(res.body) as Map<String, dynamic>)['token'] as String;
  }

  Future<List<CuentaCaja>> cuentasAbiertas() async {
    final res = await http.get(Uri.parse('$_base/cuentas-abiertas'), headers: _auth);
    _verificar(res, 'No se pudieron cargar las mesas');
    final lista = jsonDecode(res.body) as List<dynamic>;
    return lista.map((e) => CuentaCaja.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// A diferencia del listado, trae el nombre de cada plato.
  Future<CuentaCaja> detalleCuenta(String cuentaId) async {
    final res = await http.get(Uri.parse('$_base/cuentas/$cuentaId'), headers: _auth);
    _verificar(res, 'No se pudo cargar la cuenta');
    return CuentaCaja.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
  }

  Future<void> cerrarCuenta(String cuentaId) async {
    final res = await http.post(Uri.parse('$_base/cuentas/$cuentaId/cerrar'), headers: _auth);
    _verificar(res, 'No se pudo cerrar la cuenta');
  }

  Future<void> cancelarPedido(String pedidoId) async {
    final res = await http.post(Uri.parse('$_base/pedidos/$pedidoId/cancelar'), headers: _auth);
    _verificar(res, 'No se pudo cancelar el pedido');
  }
}
