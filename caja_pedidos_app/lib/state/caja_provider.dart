import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/cuenta_caja.dart';
import '../services/api_caja.dart';
import '../services/sesion_store.dart';
import '../services/vida_token.dart';

// "Mesa 2" antes que "Mesa 10": se ordena por el número de la etiqueta.
int _compararMesas(CuentaCaja a, CuentaCaja b) {
  final na = RegExp(r'\d+').firstMatch(a.mesa);
  final nb = RegExp(r'\d+').firstMatch(b.mesa);
  if (na != null && nb != null) {
    final c = int.parse(na.group(0)!).compareTo(int.parse(nb.group(0)!));
    if (c != 0) return c;
  }
  return a.mesa.compareTo(b.mesa);
}

class CajaProvider extends ChangeNotifier {
  final SesionStore _store = SesionStore();

  ApiCaja? _api;
  String? usuario;

  List<CuentaCaja> cuentas = [];
  String? seleccionadaId;
  CuentaCaja? _detalle; // la cuenta seleccionada, con el nombre de cada plato

  bool _inicializado = false;
  bool _consultando = false;
  bool _repetir = false;
  bool _renovando = false;
  DateTime? _ultimaRenovacion;
  Timer? _pollTimer;

  bool sinConexion = false;
  bool ocupado = false; // login en curso
  String? error; // se muestra en el login
  String? aviso; // se muestra arriba del tablero

  bool get tieneSesion => _api != null;
  bool get inicializado => _inicializado;

  /// La cuenta seleccionada, o null si no hay ninguna o ya no está abierta.
  CuentaCaja? get cuentaSeleccionada {
    final id = seleccionadaId;
    if (id == null) return null;

    CuentaCaja? deLista;
    for (final c in cuentas) {
      if (c.id == id) {
        deLista = c;
        break;
      }
    }
    if (deLista == null) return null;

    final d = _detalle;
    return (d != null && d.id == id) ? d : deLista;
  }

  // ---- Sesión ----

  Future<void> intentarRestaurarSesion() async {
    final datos = await _store.cargarSesion();
    if (datos == null) return;

    usuario = datos['usuario'];
    _api = ApiCaja(
      baseUrl: datos['apiUrl']!,
      restauranteId: datos['restauranteId']!,
      token: datos['token'],
    );
    _arrancar();
    notifyListeners();
  }

  Future<bool> iniciarSesion({
    required String apiUrl,
    required String restauranteId,
    required String usuarioIngresado,
    required String pin,
  }) async {
    ocupado = true;
    error = null;
    notifyListeners();
    try {
      final api = ApiCaja(baseUrl: apiUrl.trim(), restauranteId: restauranteId.trim());
      final token = await api.login(usuarioIngresado.trim(), pin);
      api.token = token;

      _api = api;
      usuario = usuarioIngresado.trim();
      await _store.guardar(
        apiUrl: api.baseUrl,
        restauranteId: api.restauranteId,
        usuario: usuario!,
        token: token,
      );

      _arrancar();
      ocupado = false;
      notifyListeners();
      return true;
    } catch (e) {
      error = e is ApiException
          ? e.mensaje
          : 'No se pudo conectar con el servidor. Revisá la URL y la red.';
      ocupado = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> cerrarSesion({String? mensaje}) async {
    _pollTimer?.cancel();
    _pollTimer = null;
    await _store.limpiarToken();
    _api = null;
    cuentas = [];
    seleccionadaId = null;
    _detalle = null;
    _inicializado = false;
    sinConexion = false;
    aviso = null;
    error = mensaje;
    notifyListeners();
  }

  void limpiarAviso() {
    aviso = null;
    notifyListeners();
  }

  // ---- Selección ----

  void seleccionar(String cuentaId) {
    seleccionadaId = cuentaId;
    _detalle = null;
    notifyListeners();
    unawaited(_cargarDetalle(cuentaId));
  }

  void deseleccionar() {
    seleccionadaId = null;
    _detalle = null;
    notifyListeners();
  }

  Future<void> _cargarDetalle(String cuentaId) async {
    try {
      final d = await _api!.detalleCuenta(cuentaId);
      if (seleccionadaId == cuentaId) {
        _detalle = d;
        notifyListeners();
      }
    } catch (_) {
      // Si falla, se sigue mostrando la versión del listado; el próximo
      // ciclo lo vuelve a intentar.
    }
  }

  // ---- Sincronización ----

  void _arrancar() {
    _pollTimer?.cancel();
    _inicializado = false;
    cuentas = [];
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _consultar());
    unawaited(_consultar());
  }

  // Pide una actualización ya, sin esperar al próximo ciclo. Si hay una en
  // curso, se repite apenas termine (esa podría traer datos viejos).
  void _refrescarYa() {
    if (_consultando) {
      _repetir = true;
    } else {
      unawaited(_consultar());
    }
  }

  Future<void> _consultar() async {
    if (_api == null || _consultando) return;
    _consultando = true;
    try {
      await _renovarTokenSiHaceFalta();
      if (_api == null) return; // la renovación falló por sesión vencida

      final lista = await _api!.cuentasAbiertas();
      lista.sort(_compararMesas);

      // Si hay una cuenta seleccionada, se actualiza también su detalle.
      final sel = seleccionadaId;
      CuentaCaja? detalle;
      if (sel != null && lista.any((c) => c.id == sel)) {
        detalle = await _api!.detalleCuenta(sel);
      }

      cuentas = lista;
      if (seleccionadaId == sel) {
        if (sel != null && detalle == null) {
          // La cuenta ya no está abierta (la cerró alguien más).
          seleccionadaId = null;
          _detalle = null;
        } else {
          _detalle = detalle;
        }
      }
      _inicializado = true;
      sinConexion = false;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await cerrarSesion(mensaje: 'Tu sesión venció. Ingresá de nuevo.');
      } else {
        _marcarSinConexion();
      }
    } catch (_) {
      _marcarSinConexion();
    } finally {
      _consultando = false;
      if (_repetir) {
        _repetir = false;
        unawaited(_consultar());
      }
    }
  }

  void _marcarSinConexion() {
    if (!sinConexion) {
      sinConexion = true;
      notifyListeners();
    }
  }

  // Renueva el token cuando ya pasó la mitad de su vida, sin pedir el PIN.
  Future<void> _renovarTokenSiHaceFalta() async {
    final api = _api;
    final token = api?.token;
    if (api == null || token == null || _renovando) return;

    final vida = VidaToken.leer(token);
    if (vida == null || !vida.convieneRenovar) return;

    // Tope de seguridad: si el reloj del dispositivo está desfasado, no se
    // insiste más de una vez por minuto.
    final ultima = _ultimaRenovacion;
    if (ultima != null && DateTime.now().difference(ultima) < const Duration(minutes: 1)) {
      return;
    }

    _renovando = true;
    _ultimaRenovacion = DateTime.now();
    try {
      final nuevo = await api.renovar();
      api.token = nuevo;
      await _store.guardarToken(nuevo);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await cerrarSesion(mensaje: 'Tu sesión venció. Ingresá de nuevo.');
      }
    } catch (_) {
      // Sin red: el token actual sigue valiendo, se reintenta más adelante.
    } finally {
      _renovando = false;
    }
  }

  // ---- Acciones de caja ----

  Future<bool> _ejecutar(Future<void> Function() accion) async {
    if (_api == null) return false;
    aviso = null;
    try {
      await accion();
      notifyListeners();
      _refrescarYa();
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await cerrarSesion(mensaje: 'Tu sesión venció. Ingresá de nuevo.');
      } else {
        aviso = e.mensaje;
        notifyListeners();
        _refrescarYa();
      }
      return false;
    } catch (_) {
      aviso = 'Sin conexión: no se pudo completar la acción. Reintentá.';
      notifyListeners();
      return false;
    }
  }

  /// Cierra la cuenta (la mesa queda libre para el próximo cliente).
  Future<bool> cerrarCuenta(String cuentaId) {
    return _ejecutar(() async {
      await _api!.cerrarCuenta(cuentaId);
      // Se saca de la lista ya mismo, sin esperar al próximo ciclo.
      cuentas = cuentas.where((c) => c.id != cuentaId).toList();
      if (seleccionadaId == cuentaId) {
        seleccionadaId = null;
        _detalle = null;
      }
    });
  }

  Future<bool> cancelarPedido(String pedidoId) {
    return _ejecutar(() => _api!.cancelarPedido(pedidoId));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}
