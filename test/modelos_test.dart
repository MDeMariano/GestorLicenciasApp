import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_licencias/api/cliente_api.dart';
import 'package:gestor_licencias/api/modelos.dart';

void main() {
  test('lee una licencia de la API', () {
    final l = Licencia.desdeJson({
      'id': 'a',
      'version': 2,
      'productoId': 'p',
      'productoCodigo': 'PROD',
      'productoNombre': 'Producto',
      'clave': 'AAAAA-BBBBB-CCCCC-DDDDD-EEEEE-FFFFF',
      'titular': 'Cliente',
      'email': null,
      'notas': null,
      'activa': true,
      'caducaEn': null,
      'maxEquipos': null,
      'estado': 'ACTIVA',
      'equipos': 0,
      'ultimaValidacion': null,
      'creadaEn': '2026-12-01T09:00:00Z',
      'actualizadaEn': '2026-12-01T09:00:00Z',
    });
    expect(l.estado, EstadoLicencia.activa);
    expect(l.caducaEn, isNull);
    expect(l.maxEquipos, isNull);
  });

  test('la caducidad nula se envía como null y la fecha en UTC', () {
    final sin = DatosLicencia(titular: 'X', activa: true).aJson();
    expect(sin['caducaEn'], isNull);
    final con = DatosLicencia(titular: 'X', activa: false, caducaEn: DateTime.utc(2027, 1, 1)).aJson();
    expect(con['caducaEn'], '2027-01-01T00:00:00.000Z');
  });

  test('solo se admite https salvo en la propia máquina', () {
    expect(ClienteApi.validarServidor('https://185.230.55.65:9444'), isNull);
    expect(ClienteApi.validarServidor('http://localhost:8091'), isNull);
    expect(ClienteApi.validarServidor('http://185.230.55.65:9444'), isNotNull);
    expect(ClienteApi.validarServidor('nada'), isNotNull);
  });
}
