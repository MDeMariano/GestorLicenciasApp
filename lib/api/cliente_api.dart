import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'modelos.dart';

/// Error devuelto por la API (o de conexión) con un mensaje listo para mostrar.
class ExcepcionApi implements Exception {
  ExcepcionApi(this.estado, this.codigo, this.mensaje, {this.campos = const {}});

  /// Código HTTP (0 si no hubo respuesta).
  final int estado;
  final String codigo;
  final String mensaje;

  /// Errores de validación por campo.
  final Map<String, String> campos;

  @override
  String toString() {
    if (campos.isEmpty) return mensaje;
    return '$mensaje\n${campos.entries.map((e) => '• ${e.key}: ${e.value}').join('\n')}';
  }
}

/// Cliente HTTP de la API del gestor de licencias.
///
/// Si se indica un certificado raíz, **solo** se confía en él (y no en las autoridades
/// del sistema): así la app únicamente habla con nuestro servidor aunque use un
/// certificado propio de Caddy.
class ClienteApi {
  ClienteApi({required String servidor, String? certificadoRaiz})
    : servidor = servidor.replaceAll(RegExp(r'/+$'), ''),
      _http = _crearCliente(certificadoRaiz);

  final String servidor;
  final http.Client _http;
  String? token;

  /// Se llama cuando el servidor indica que la sesión ya no vale.
  void Function()? alCaducarSesion;

  static const _tiempoMaximo = Duration(seconds: 20);

  static http.Client _crearCliente(String? pem) {
    final HttpClient cliente;
    if (pem != null && pem.trim().isNotEmpty) {
      final contexto = SecurityContext(withTrustedRoots: false)..setTrustedCertificatesBytes(utf8.encode(pem));
      cliente = HttpClient(context: contexto);
    } else {
      cliente = HttpClient();
    }
    cliente
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'GestorLicenciasApp/1.0';
    return IOClient(cliente);
  }

  /// Comprueba que la dirección es válida: HTTPS obligatorio salvo en la propia máquina.
  static String? validarServidor(String url) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Escribe una dirección completa, por ejemplo https://185.230.55.65:9444';
    }
    final local = uri.host == 'localhost' || uri.host == '127.0.0.1' || uri.host == '::1';
    if (uri.scheme != 'https' && !(uri.scheme == 'http' && local)) {
      return 'Por seguridad la dirección debe empezar por https://';
    }
    return null;
  }

  void cerrar() => _http.close();

  Future<dynamic> _peticion(String metodo, String ruta, {Object? cuerpo, Map<String, String?>? consulta}) async {
    final parametros = <String, String>{
      for (final e in (consulta ?? const <String, String?>{}).entries)
        if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
    };
    var uri = Uri.parse('$servidor$ruta');
    if (parametros.isNotEmpty) uri = uri.replace(queryParameters: parametros);

    final req = http.Request(metodo, uri)..headers['Accept'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (cuerpo != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(cuerpo);
    }

    final http.Response resp;
    try {
      resp = await http.Response.fromStream(await _http.send(req).timeout(_tiempoMaximo)).timeout(_tiempoMaximo);
    } on HandshakeException catch (_) {
      throw ExcepcionApi(
        0,
        'CERTIFICADO',
        'No se puede verificar el certificado del servidor. Revisa el certificado raíz en la configuración del servidor.',
      );
    } on TlsException catch (_) {
      throw ExcepcionApi(0, 'CERTIFICADO', 'Error de seguridad en la conexión (TLS).');
    } on SocketException catch (_) {
      throw ExcepcionApi(0, 'SIN_CONEXION', 'No se puede conectar con el servidor. Revisa la dirección y la conexión.');
    } on TimeoutException catch (_) {
      throw ExcepcionApi(0, 'TIEMPO_AGOTADO', 'El servidor no responde. Inténtalo de nuevo.');
    } on http.ClientException catch (e) {
      throw ExcepcionApi(0, 'SIN_CONEXION', 'Error de conexión: ${e.message}');
    }

    final texto = utf8.decode(resp.bodyBytes);
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return texto.isEmpty ? null : jsonDecode(texto);
    }

    var codigo = 'ERROR_${resp.statusCode}';
    var mensaje = 'Error del servidor (${resp.statusCode}).';
    final campos = <String, String>{};
    try {
      final j = jsonDecode(texto) as Map<String, dynamic>;
      codigo = j['codigo'] as String? ?? codigo;
      mensaje = j['mensaje'] as String? ?? mensaje;
      for (final c in (j['campos'] as List? ?? const [])) {
        campos[c['campo'] as String] = c['mensaje'] as String;
      }
    } catch (_) {
      // respuesta que no es JSON (p. ej. un proxy): se queda el mensaje genérico
    }
    if (resp.statusCode == 401 && codigo == 'NO_AUTENTICADO' && token != null) {
      token = null;
      alCaducarSesion?.call();
    }
    throw ExcepcionApi(resp.statusCode, codigo, mensaje, campos: campos);
  }

  // ---------------- Conexión y sesión ----------------

  /// Devuelve normalmente si el servidor responde como la API esperada.
  Future<void> probarConexion() async {
    try {
      await _peticion('GET', '/api/auth/yo');
    } on ExcepcionApi catch (e) {
      if (e.estado == 401 && e.codigo == 'NO_AUTENTICADO') return;
      if (e.estado != 0) {
        throw ExcepcionApi(e.estado, e.codigo, 'El servidor responde, pero no parece el gestor de licencias.');
      }
      rethrow;
    }
  }

  Future<ResultadoLogin> iniciarSesion(String usuario, String contrasena, {String? codigo}) async {
    final j =
        await _peticion(
              'POST',
              '/api/auth/login',
              cuerpo: {
                'usuario': usuario,
                'contrasena': contrasena,
                if (codigo != null && codigo.isNotEmpty) 'codigo': codigo,
              },
            )
            as Map<String, dynamic>;
    token = j['token'] as String;
    return ResultadoLogin(token: token!, usuario: j['usuario'] as String, totpActivo: j['totpActivo'] as bool);
  }

  Future<void> cerrarSesion() async {
    try {
      await _peticion('POST', '/api/auth/logout');
    } finally {
      token = null;
    }
  }

  Future<DatosUsuario> yo() async =>
      DatosUsuario.desdeJson(await _peticion('GET', '/api/auth/yo') as Map<String, dynamic>);

  Future<void> cambiarContrasena(String actual, String nueva) =>
      _peticion('POST', '/api/auth/contrasena', cuerpo: {'actual': actual, 'nueva': nueva});

  Future<({String secreto, String uri})> prepararTotp() async {
    final j = await _peticion('POST', '/api/auth/2fa/preparar') as Map<String, dynamic>;
    return (secreto: j['secreto'] as String, uri: j['uri'] as String);
  }

  Future<void> activarTotp(String codigo) => _peticion('POST', '/api/auth/2fa/activar', cuerpo: {'codigo': codigo});

  Future<void> desactivarTotp(String contrasena, String codigo) =>
      _peticion('POST', '/api/auth/2fa/desactivar', cuerpo: {'contrasena': contrasena, 'codigo': codigo});

  // ---------------- Productos ----------------

  Future<List<Producto>> productos() async => (await _peticion('GET', '/api/productos') as List)
      .map((e) => Producto.desdeJson(e as Map<String, dynamic>))
      .toList();

  Future<Producto> crearProducto(String codigo, String nombre, String? descripcion) async => Producto.desdeJson(
    await _peticion('POST', '/api/productos', cuerpo: {'codigo': codigo, 'nombre': nombre, 'descripcion': descripcion})
        as Map<String, dynamic>,
  );

  Future<Producto> actualizarProducto(Producto p, String nombre, String? descripcion) async => Producto.desdeJson(
    await _peticion(
          'PUT',
          '/api/productos/${p.id}',
          cuerpo: {'nombre': nombre, 'descripcion': descripcion, 'version': p.version},
        )
        as Map<String, dynamic>,
  );

  Future<void> borrarProducto(String id) => _peticion('DELETE', '/api/productos/$id');

  Future<ClavePublica> clavePublica(String id) async =>
      ClavePublica.desdeJson(await _peticion('GET', '/api/productos/$id/clave-publica') as Map<String, dynamic>);

  // ---------------- Licencias ----------------

  Future<Pagina<Licencia>> licencias({
    String? productoId,
    EstadoLicencia? estado,
    String? texto,
    int pagina = 0,
    int tamano = 50,
  }) async {
    final j =
        await _peticion(
              'GET',
              '/api/licencias',
              consulta: {
                'productoId': productoId,
                'estado': estado?.api,
                'texto': texto?.trim(),
                'pagina': '$pagina',
                'tamano': '$tamano',
              },
            )
            as Map<String, dynamic>;
    return Pagina.desdeJson(j, Licencia.desdeJson);
  }

  Future<Licencia> crearLicencia(String productoId, DatosLicencia datos) async => Licencia.desdeJson(
    await _peticion('POST', '/api/licencias', cuerpo: {'productoId': productoId, ...datos.aJson()})
        as Map<String, dynamic>,
  );

  Future<Licencia> actualizarLicencia(Licencia l, DatosLicencia datos) async => Licencia.desdeJson(
    await _peticion('PUT', '/api/licencias/${l.id}', cuerpo: {...datos.aJson(), 'version': l.version})
        as Map<String, dynamic>,
  );

  Future<void> borrarLicencia(String id) => _peticion('DELETE', '/api/licencias/$id');

  Future<Licencia> regenerarClave(String id) async =>
      Licencia.desdeJson(await _peticion('POST', '/api/licencias/$id/regenerar-clave') as Map<String, dynamic>);

  Future<List<Equipo>> equipos(String licenciaId) async =>
      (await _peticion('GET', '/api/licencias/$licenciaId/equipos') as List)
          .map((e) => Equipo.desdeJson(e as Map<String, dynamic>))
          .toList();

  Future<void> liberarEquipo(String licenciaId, String equipoId) =>
      _peticion('DELETE', '/api/licencias/$licenciaId/equipos/$equipoId');

  // ---------------- Auditoría ----------------

  Future<Pagina<RegistroAuditoria>> auditoria({int pagina = 0, int tamano = 50}) async {
    final j =
        await _peticion('GET', '/api/auditoria', consulta: {'pagina': '$pagina', 'tamano': '$tamano'})
            as Map<String, dynamic>;
    return Pagina.desdeJson(j, RegistroAuditoria.desdeJson);
  }
}
