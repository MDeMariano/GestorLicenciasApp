import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

class PantallaCuenta extends StatefulWidget {
  const PantallaCuenta({super.key});

  @override
  State<PantallaCuenta> createState() => _PantallaCuentaState();
}

class _PantallaCuentaState extends State<PantallaCuenta> {
  DatosUsuario? _datos;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final d = await context.read<Sesion>().api.yo();
      if (!mounted) return;
      setState(() => _datos = d);
      context.read<Sesion>().actualizarTotp(d.totpActivo);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    return ListView(
      children: [
        Cabecera(titulo: 'Mi cuenta', subtitulo: 'Usuario ${sesion.usuario}'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            children: [
              SizedBox(width: 440, child: _TarjetaContrasena(alCambiar: _cargar)),
              SizedBox(
                width: 440,
                child: _TarjetaTotp(activo: sesion.totpActivo, alCambiar: _cargar),
              ),
              SizedBox(
                width: 440,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Servidor', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        SelectableText(sesion.servidor ?? ''),
                        Text(
                          sesion.certificadoRaiz == null ? 'Certificado público' : 'Certificado raíz propio fijado',
                          style: TextStyle(color: Theme.of(context).hintColor),
                        ),
                        const SizedBox(height: 8),
                        if (_datos != null) ...[
                          Text('Último acceso: ${fechaHora(_datos!.ultimoAcceso)}'),
                          Text('Contraseña cambiada: ${fechaHora(_datos!.contrasenaCambiadaEn)}'),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TarjetaContrasena extends StatefulWidget {
  const _TarjetaContrasena({required this.alCambiar});

  final VoidCallback alCambiar;

  @override
  State<_TarjetaContrasena> createState() => _TarjetaContrasenaState();
}

class _TarjetaContrasenaState extends State<_TarjetaContrasena> {
  final _formulario = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetir = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetir.dispose();
    super.dispose();
  }

  String? _validarNueva(String? v) {
    if (v == null || v.length < 12) return 'Mínimo 12 caracteres';
    var tipos = 0;
    if (RegExp('[a-z]').hasMatch(v)) tipos++;
    if (RegExp('[A-Z]').hasMatch(v)) tipos++;
    if (RegExp('[0-9]').hasMatch(v)) tipos++;
    if (RegExp('[^A-Za-z0-9]').hasMatch(v)) tipos++;
    return tipos < 3 ? 'Combina al menos 3: minúsculas, mayúsculas, números, símbolos' : null;
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() => _guardando = true);
    try {
      await context.read<Sesion>().api.cambiarContrasena(_actual.text, _nueva.text);
      if (!mounted) return;
      _formulario.currentState!.reset();
      _actual.clear();
      _nueva.clear();
      _repetir.clear();
      mostrarMensaje(context, 'Contraseña cambiada. Se han cerrado las sesiones en otros equipos.');
      widget.alCambiar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const borde = OutlineInputBorder();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formulario,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Cambiar contraseña', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextFormField(
                controller: _actual,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Contraseña actual', border: borde),
                validator: (v) => (v == null || v.isEmpty) ? 'Obligatoria' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nueva,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nueva contraseña', border: borde),
                validator: _validarNueva,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _repetir,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Repite la nueva contraseña', border: borde),
                validator: (v) => v != _nueva.text ? 'No coincide' : null,
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(onPressed: _guardando ? null : _guardar, child: const Text('Cambiar contraseña')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaTotp extends StatefulWidget {
  const _TarjetaTotp({required this.activo, required this.alCambiar});

  final bool activo;
  final VoidCallback alCambiar;

  @override
  State<_TarjetaTotp> createState() => _TarjetaTotpState();
}

class _TarjetaTotpState extends State<_TarjetaTotp> {
  final _codigo = TextEditingController();
  final _contrasena = TextEditingController();
  ({String secreto, String uri})? _preparado;
  bool _trabajando = false;

  @override
  void dispose() {
    _codigo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _accion(Future<void> Function() f) async {
    setState(() => _trabajando = true);
    try {
      await f();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  Future<void> _preparar() => _accion(() async {
    final p = await context.read<Sesion>().api.prepararTotp();
    setState(() => _preparado = p);
  });

  Future<void> _activar() => _accion(() async {
    await context.read<Sesion>().api.activarTotp(_codigo.text.trim());
    if (!mounted) return;
    setState(() {
      _preparado = null;
      _codigo.clear();
    });
    mostrarMensaje(context, 'Verificación en dos pasos activada');
    widget.alCambiar();
  });

  Future<void> _desactivar() => _accion(() async {
    await context.read<Sesion>().api.desactivarTotp(_contrasena.text, _codigo.text.trim());
    if (!mounted) return;
    _codigo.clear();
    _contrasena.clear();
    mostrarMensaje(context, 'Verificación en dos pasos desactivada');
    widget.alCambiar();
  });

  Widget _campoCodigo() => TextField(
    controller: _codigo,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
    decoration: const InputDecoration(labelText: 'Código de 6 cifras', border: OutlineInputBorder()),
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final List<Widget> contenido;
    if (widget.activo) {
      contenido = [
        const Row(
          children: [
            Icon(Icons.verified_user, color: Colors.green),
            SizedBox(width: 8),
            Text('Activada'),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Para desactivarla, confirma tu contraseña y un código actual:'),
        const SizedBox(height: 10),
        TextField(
          controller: _contrasena,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Contraseña', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 10),
        _campoCodigo(),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(onPressed: _trabajando ? null : _desactivar, child: const Text('Desactivar')),
        ),
      ];
    } else if (_preparado == null) {
      contenido = [
        const Text(
          'Añade un código del móvil (Google Authenticator, Microsoft Authenticator, Aegis…) '
          'además de la contraseña. Muy recomendable.',
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _trabajando ? null : _preparar,
            icon: const Icon(Icons.qr_code),
            label: const Text('Configurar'),
          ),
        ),
      ];
    } else {
      contenido = [
        const Text('1. Escanea este código con tu aplicación de autenticación:'),
        const SizedBox(height: 12),
        Center(
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            child: QrImageView(data: _preparado!.uri, size: 200),
          ),
        ),
        const SizedBox(height: 8),
        const Text('O escribe esta clave a mano:'),
        SelectableText(_preparado!.secreto, style: estiloMono.copyWith(fontSize: 13)),
        const SizedBox(height: 12),
        const Text('2. Escribe el código que te muestra:'),
        const SizedBox(height: 8),
        _campoCodigo(),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: () => setState(() => _preparado = null), child: const Text('Cancelar')),
            const SizedBox(width: 8),
            FilledButton(onPressed: _trabajando ? null : _activar, child: const Text('Activar')),
          ],
        ),
      ];
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Verificación en dos pasos', style: t.titleMedium),
            const SizedBox(height: 12),
            ...contenido,
          ],
        ),
      ),
    );
  }
}
