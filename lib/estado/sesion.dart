import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/cliente_api.dart';

/// Configuración del servidor y sesión del usuario.
///
/// El token de sesión solo vive en memoria: al cerrar la app hay que volver a entrar.
class Sesion extends ChangeNotifier {
  static const _claveServidor = 'servidor';
  static const _claveCertificado = 'certificado_raiz';

  bool cargada = false;
  String? servidor;
  String? certificadoRaiz;
  String? _servidorGuardado;
  ClienteApi? _api;
  String? usuario;
  bool totpActivo = false;

  /// Mensaje que se enseña en la pantalla de entrada (p. ej. sesión caducada).
  String? aviso;

  ClienteApi get api => _api!;
  bool get configurada => servidor != null;
  bool get conectado => usuario != null;
  bool get hayServidorGuardado => _servidorGuardado != null;
  String? get servidorGuardado => _servidorGuardado;

  Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    servidor = prefs.getString(_claveServidor);
    _servidorGuardado = servidor;
    certificadoRaiz = prefs.getString(_claveCertificado);
    if (servidor != null) _crearCliente();
    cargada = true;
    notifyListeners();
  }

  Future<void> guardarServidor(String url, String? certificado) async {
    final prefs = await SharedPreferences.getInstance();
    servidor = url.trim().replaceAll(RegExp(r'/+$'), '');
    certificadoRaiz = (certificado == null || certificado.trim().isEmpty) ? null : certificado.trim();
    await prefs.setString(_claveServidor, servidor!);
    _servidorGuardado = servidor;
    if (certificadoRaiz == null) {
      await prefs.remove(_claveCertificado);
    } else {
      await prefs.setString(_claveCertificado, certificadoRaiz!);
    }
    usuario = null;
    _crearCliente();
    notifyListeners();
  }

  /// Vuelve a la pantalla de configuración del servidor.
  void editarServidor() {
    _api?.token = null;
    usuario = null;
    servidor = null;
    notifyListeners();
  }

  void cancelarEdicionServidor() {
    servidor = _servidorGuardado;
    notifyListeners();
  }

  void _crearCliente() {
    _api?.cerrar();
    _api = ClienteApi(servidor: servidor!, certificadoRaiz: certificadoRaiz)
      ..alCaducarSesion = () {
        usuario = null;
        aviso = 'Tu sesión ha caducado. Vuelve a entrar.';
        notifyListeners();
      };
  }

  Future<void> iniciarSesion(String nombre, String contrasena, {String? codigo}) async {
    final r = await api.iniciarSesion(nombre, contrasena, codigo: codigo);
    usuario = r.usuario;
    totpActivo = r.totpActivo;
    aviso = null;
    notifyListeners();
  }

  Future<void> cerrarSesion() async {
    try {
      await api.cerrarSesion();
    } catch (_) {
      // aunque falle la llamada, en local la sesión se cierra igual
    }
    usuario = null;
    aviso = null;
    notifyListeners();
  }

  void actualizarTotp(bool activo) {
    totpActivo = activo;
    notifyListeners();
  }
}
