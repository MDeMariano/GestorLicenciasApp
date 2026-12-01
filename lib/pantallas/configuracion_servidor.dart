import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

/// Dirección del servidor y, si usa un certificado propio, su certificado raíz.
class PantallaConfiguracionServidor extends StatefulWidget {
  const PantallaConfiguracionServidor({super.key});

  @override
  State<PantallaConfiguracionServidor> createState() => _PantallaConfiguracionServidorState();
}

class _PantallaConfiguracionServidorState extends State<PantallaConfiguracionServidor> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _url;
  late final TextEditingController _certificado;
  bool _probando = false;
  String? _resultado;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    final sesion = context.read<Sesion>();
    _url = TextEditingController(text: sesion.servidorGuardado ?? 'https://');
    _certificado = TextEditingController(text: sesion.certificadoRaiz ?? '');
  }

  @override
  void dispose() {
    _url.dispose();
    _certificado.dispose();
    super.dispose();
  }

  Future<void> _cargarCertificado() async {
    final fichero = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'Certificados', extensions: ['crt', 'pem', 'cer']),
      ],
    );
    if (fichero == null) return;
    final texto = utf8.decode(await fichero.readAsBytes(), allowMalformed: true);
    if (!texto.contains('-----BEGIN CERTIFICATE-----')) {
      if (mounted) mostrarMensaje(context, 'El fichero no es un certificado en formato PEM.', error: true);
      return;
    }
    setState(() => _certificado.text = texto.trim());
  }

  String? _validarCertificado(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    if (!v.contains('-----BEGIN CERTIFICATE-----') || !v.contains('-----END CERTIFICATE-----')) {
      return 'Pega el certificado completo en formato PEM';
    }
    return null;
  }

  Future<void> _probar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() {
      _probando = true;
      _resultado = null;
    });
    final cliente = ClienteApi(servidor: _url.text.trim(), certificadoRaiz: _certificado.text);
    try {
      await cliente.probarConexion();
      setState(() {
        _ok = true;
        _resultado = 'Conexión correcta con el gestor de licencias.';
      });
    } catch (e) {
      setState(() {
        _ok = false;
        _resultado = e.toString();
      });
    } finally {
      cliente.cerrar();
      if (mounted) setState(() => _probando = false);
    }
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    await context.read<Sesion>().guardarServidor(_url.text, _certificado.text);
  }

  @override
  Widget build(BuildContext context) {
    final sesion = context.read<Sesion>();
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formulario,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.dns_outlined, size: 32),
                          const SizedBox(width: 12),
                          Text('Servidor', style: Theme.of(context).textTheme.headlineSmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text('Dirección de la API del gestor de licencias.'),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _url,
                        decoration: const InputDecoration(
                          labelText: 'Dirección del servidor',
                          hintText: 'https://185.230.55.65:9444',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.link),
                        ),
                        validator: (v) => ClienteApi.validarServidor(v ?? ''),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text('Certificado raíz (opcional)', style: Theme.of(context).textTheme.titleSmall),
                          ),
                          TextButton.icon(
                            onPressed: _cargarCertificado,
                            icon: const Icon(Icons.file_open_outlined),
                            label: const Text('Cargar fichero…'),
                          ),
                        ],
                      ),
                      const Text(
                        'Solo si el servidor usa un certificado propio (sin dominio). Con él, la app solo '
                        'confiará en ese servidor. Si el servidor tiene un certificado público, déjalo vacío.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _certificado,
                        maxLines: 6,
                        style: estiloMono.copyWith(fontSize: 11),
                        decoration: const InputDecoration(
                          hintText: '-----BEGIN CERTIFICATE-----\n…\n-----END CERTIFICATE-----',
                          border: OutlineInputBorder(),
                        ),
                        validator: _validarCertificado,
                      ),
                      if (_resultado != null) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Icon(
                              _ok ? Icons.check_circle : Icons.error,
                              color: _ok ? Colors.green : Theme.of(context).colorScheme.error,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_resultado!)),
                          ],
                        ),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          if (sesion.hayServidorGuardado)
                            TextButton(
                              onPressed: () => context.read<Sesion>().cancelarEdicionServidor(),
                              child: const Text('Cancelar'),
                            ),
                          const Spacer(),
                          OutlinedButton.icon(
                            onPressed: _probando ? null : _probar,
                            icon: _probando
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.wifi_tethering),
                            label: const Text('Probar conexión'),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            onPressed: _guardar,
                            icon: const Icon(Icons.save),
                            label: const Text('Guardar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
