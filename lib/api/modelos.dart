/// Modelos de datos que devuelve la API.
library;

DateTime? _fecha(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

class Producto {
  Producto({
    required this.id,
    required this.version,
    required this.codigo,
    required this.nombre,
    this.descripcion,
    required this.licencias,
    required this.creadoEn,
  });

  final String id;
  final int version;
  final String codigo;
  final String nombre;
  final String? descripcion;
  final int licencias;
  final DateTime creadoEn;

  factory Producto.desdeJson(Map<String, dynamic> j) => Producto(
    id: j['id'] as String,
    version: (j['version'] as num).toInt(),
    codigo: j['codigo'] as String,
    nombre: j['nombre'] as String,
    descripcion: j['descripcion'] as String?,
    licencias: (j['licencias'] as num?)?.toInt() ?? 0,
    creadoEn: _fecha(j['creadoEn'])!,
  );
}

class ClavePublica {
  ClavePublica({required this.codigo, required this.pem, required this.x509Base64, required this.brutaBase64});

  final String codigo;
  final String pem;
  final String x509Base64;
  final String brutaBase64;

  factory ClavePublica.desdeJson(Map<String, dynamic> j) => ClavePublica(
    codigo: j['codigo'] as String,
    pem: j['pem'] as String,
    x509Base64: j['x509Base64'] as String,
    brutaBase64: j['brutaBase64'] as String,
  );
}

enum EstadoLicencia {
  activa('ACTIVA', 'Activa'),
  inactiva('INACTIVA', 'Inactiva'),
  caducada('CADUCADA', 'Caducada');

  const EstadoLicencia(this.api, this.texto);
  final String api;
  final String texto;

  static EstadoLicencia desdeApi(String v) => values.firstWhere((e) => e.api == v);
}

class Licencia {
  Licencia({
    required this.id,
    required this.version,
    required this.productoId,
    required this.productoCodigo,
    required this.productoNombre,
    required this.clave,
    required this.titular,
    this.email,
    this.notas,
    required this.activa,
    this.caducaEn,
    this.maxEquipos,
    required this.estado,
    required this.equipos,
    this.ultimaValidacion,
    required this.creadaEn,
    required this.actualizadaEn,
  });

  final String id;
  final int version;
  final String productoId;
  final String productoCodigo;
  final String productoNombre;
  final String clave;
  final String titular;
  final String? email;
  final String? notas;
  final bool activa;

  /// Null: no caduca nunca.
  final DateTime? caducaEn;

  /// Null: sin límite de equipos.
  final int? maxEquipos;
  final EstadoLicencia estado;
  final int equipos;
  final DateTime? ultimaValidacion;
  final DateTime creadaEn;
  final DateTime actualizadaEn;

  factory Licencia.desdeJson(Map<String, dynamic> j) => Licencia(
    id: j['id'] as String,
    version: (j['version'] as num).toInt(),
    productoId: j['productoId'] as String,
    productoCodigo: j['productoCodigo'] as String,
    productoNombre: j['productoNombre'] as String,
    clave: j['clave'] as String,
    titular: j['titular'] as String,
    email: j['email'] as String?,
    notas: j['notas'] as String?,
    activa: j['activa'] as bool,
    caducaEn: _fecha(j['caducaEn']),
    maxEquipos: (j['maxEquipos'] as num?)?.toInt(),
    estado: EstadoLicencia.desdeApi(j['estado'] as String),
    equipos: (j['equipos'] as num?)?.toInt() ?? 0,
    ultimaValidacion: _fecha(j['ultimaValidacion']),
    creadaEn: _fecha(j['creadaEn'])!,
    actualizadaEn: _fecha(j['actualizadaEn'])!,
  );
}

/// Datos editables de una licencia.
class DatosLicencia {
  DatosLicencia({required this.titular, this.email, this.notas, required this.activa, this.caducaEn, this.maxEquipos});

  final String titular;
  final String? email;
  final String? notas;
  final bool activa;
  final DateTime? caducaEn;
  final int? maxEquipos;

  factory DatosLicencia.de(Licencia l) => DatosLicencia(
    titular: l.titular,
    email: l.email,
    notas: l.notas,
    activa: l.activa,
    caducaEn: l.caducaEn,
    maxEquipos: l.maxEquipos,
  );

  DatosLicencia conActiva(bool activa) => DatosLicencia(
    titular: titular,
    email: email,
    notas: notas,
    activa: activa,
    caducaEn: caducaEn,
    maxEquipos: maxEquipos,
  );

  Map<String, dynamic> aJson() => {
    'titular': titular,
    'email': (email == null || email!.trim().isEmpty) ? null : email!.trim(),
    'notas': (notas == null || notas!.trim().isEmpty) ? null : notas,
    'activa': activa,
    'caducaEn': caducaEn?.toUtc().toIso8601String(),
    'maxEquipos': maxEquipos,
  };
}

class Equipo {
  Equipo({
    required this.id,
    required this.huella,
    this.nombreEquipo,
    this.ip,
    required this.primeraVez,
    required this.ultimaVez,
  });

  final String id;
  final String huella;
  final String? nombreEquipo;
  final String? ip;
  final DateTime primeraVez;
  final DateTime ultimaVez;

  factory Equipo.desdeJson(Map<String, dynamic> j) => Equipo(
    id: j['id'] as String,
    huella: j['huella'] as String,
    nombreEquipo: j['nombreEquipo'] as String?,
    ip: j['ip'] as String?,
    primeraVez: _fecha(j['primeraVez'])!,
    ultimaVez: _fecha(j['ultimaVez'])!,
  );
}

class RegistroAuditoria {
  RegistroAuditoria({required this.id, required this.fecha, this.usuario, required this.accion, this.detalle, this.ip});

  final int id;
  final DateTime fecha;
  final String? usuario;
  final String accion;
  final String? detalle;
  final String? ip;

  factory RegistroAuditoria.desdeJson(Map<String, dynamic> j) => RegistroAuditoria(
    id: (j['id'] as num).toInt(),
    fecha: _fecha(j['fecha'])!,
    usuario: j['usuario'] as String?,
    accion: j['accion'] as String,
    detalle: j['detalle'] as String?,
    ip: j['ip'] as String?,
  );
}

class Pagina<T> {
  Pagina({required this.contenido, required this.pagina, required this.total, required this.totalPaginas});

  final List<T> contenido;
  final int pagina;
  final int total;
  final int totalPaginas;

  factory Pagina.desdeJson(Map<String, dynamic> j, T Function(Map<String, dynamic>) conversor) => Pagina(
    contenido: (j['contenido'] as List).map((e) => conversor(e as Map<String, dynamic>)).toList(),
    pagina: (j['pagina'] as num).toInt(),
    total: (j['total'] as num).toInt(),
    totalPaginas: (j['totalPaginas'] as num).toInt(),
  );
}

class ResultadoLogin {
  ResultadoLogin({required this.token, required this.usuario, required this.totpActivo});

  final String token;
  final String usuario;
  final bool totpActivo;
}

class DatosUsuario {
  DatosUsuario({required this.usuario, required this.totpActivo, this.ultimoAcceso, this.contrasenaCambiadaEn});

  final String usuario;
  final bool totpActivo;
  final DateTime? ultimoAcceso;
  final DateTime? contrasenaCambiadaEn;

  factory DatosUsuario.desdeJson(Map<String, dynamic> j) => DatosUsuario(
    usuario: j['usuario'] as String,
    totpActivo: j['totpActivo'] as bool,
    ultimoAcceso: _fecha(j['ultimoAcceso']),
    contrasenaCambiadaEn: _fecha(j['contrasenaCambiadaEn']),
  );
}
