import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../estado/sesion.dart';

class PantallaLogin extends StatefulWidget {
  const PantallaLogin({super.key});

  @override
  State<PantallaLogin> createState() => _PantallaLoginState();
}

class _PantallaLoginState extends State<PantallaLogin> {
  final _formulario = GlobalKey<FormState>();
  final _usuario = TextEditingController();
  final _contrasena = TextEditingController();
  final _codigo = TextEditingController();
  final _focoCodigo = FocusNode();
  bool _verContrasena = false;
  bool _pedirCodigo = false;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _usuario.dispose();
    _contrasena.dispose();
    _codigo.dispose();
    _focoCodigo.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (_enviando || !_formulario.currentState!.validate()) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await context.read<Sesion>().iniciarSesion(
        _usuario.text.trim(),
        _contrasena.text,
        codigo: _pedirCodigo ? _codigo.text.trim() : null,
      );
      // Raiz cambia de pantalla sola; no hay que hacer nada más
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.codigo == 'REQUIERE_2FA') {
          _pedirCodigo = true;
          _error = null;
          WidgetsBinding.instance.addPostFrameCallback((_) => _focoCodigo.requestFocus());
        } else {
          _error = e.toString();
          if (e.codigo == 'CODIGO_2FA_INCORRECTO') _codigo.clear();
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    final esquema = Theme.of(context).colorScheme;
    final aviso = _error ?? sesion.aviso;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formulario,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: Image.asset('assets/icono/icono.png', width: 72, height: 72, filterQuality: FilterQuality.medium)),
                        const SizedBox(height: 12),
                        Text(
                          'Gestor de Licencias',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          sesion.servidor ?? '',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _usuario,
                          enabled: !_pedirCodigo,
                          autofocus: true,
                          autofillHints: const [AutofillHints.username],
                          decoration: const InputDecoration(
                            labelText: 'Usuario',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.person),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribe el usuario' : null,
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _contrasena,
                          enabled: !_pedirCodigo,
                          obscureText: !_verContrasena,
                          autofillHints: const [AutofillHints.password],
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.lock),
                            suffixIcon: IconButton(
                              tooltip: _verContrasena ? 'Ocultar' : 'Mostrar',
                              icon: Icon(_verContrasena ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _verContrasena = !_verContrasena),
                            ),
                          ),
                          validator: (v) => (v == null || v.isEmpty) ? 'Escribe la contraseña' : null,
                          onFieldSubmitted: (_) => _entrar(),
                        ),
                        if (_pedirCodigo) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _codigo,
                            focusNode: _focoCodigo,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            autofillHints: const [AutofillHints.oneTimeCode],
                            decoration: const InputDecoration(
                              labelText: 'Código de verificación (6 cifras)',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.phonelink_lock),
                            ),
                            validator: (v) => (v == null || v.length != 6) ? 'El código tiene 6 cifras' : null,
                            onFieldSubmitted: (_) => _entrar(),
                          ),
                        ],
                        if (aviso != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: esquema.errorContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(aviso, style: TextStyle(color: esquema.onErrorContainer)),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _enviando ? null : _entrar,
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                          child: _enviando
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Entrar'),
                        ),
                        const SizedBox(height: 8),
                        if (_pedirCodigo)
                          TextButton(
                            onPressed: () => setState(() {
                              _pedirCodigo = false;
                              _codigo.clear();
                              _contrasena.clear();
                            }),
                            child: const Text('Volver'),
                          )
                        else
                          TextButton.icon(
                            onPressed: () => context.read<Sesion>().editarServidor(),
                            icon: const Icon(Icons.settings, size: 18),
                            label: const Text('Configurar servidor'),
                          ),
                      ],
                    ),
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
