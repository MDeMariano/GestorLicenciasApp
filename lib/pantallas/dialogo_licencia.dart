import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

/// Crea (si [licencia] es null) o edita una licencia. Devuelve la licencia guardada.
Future<Licencia?> mostrarDialogoLicencia(
  BuildContext context, {
  required List<Producto> productos,
  Licencia? licencia,
  String? productoInicial,
}) {
  return showDialog<Licencia>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DialogoLicencia(productos: productos, licencia: licencia, productoInicial: productoInicial),
  );
}

class _DialogoLicencia extends StatefulWidget {
  const _DialogoLicencia({required this.productos, this.licencia, this.productoInicial});

  final List<Producto> productos;
  final Licencia? licencia;
  final String? productoInicial;

  @override
  State<_DialogoLicencia> createState() => _DialogoLicenciaState();
}

class _DialogoLicenciaState extends State<_DialogoLicencia> {
  final _formulario = GlobalKey<FormState>();
  late final TextEditingController _titular;
  late final TextEditingController _email;
  late final TextEditingController _notas;
  late final TextEditingController _maxEquipos;
  String? _productoId;
  late bool _activa;
  late bool _sinCaducidad;
  DateTime? _caducaEn;
  bool _guardando = false;
  Map<String, String> _erroresCampo = {};

  bool get _editando => widget.licencia != null;

  @override
  void initState() {
    super.initState();
    final l = widget.licencia;
    _titular = TextEditingController(text: l?.titular ?? '');
    _email = TextEditingController(text: l?.email ?? '');
    _notas = TextEditingController(text: l?.notas ?? '');
    _maxEquipos = TextEditingController(text: l?.maxEquipos?.toString() ?? '');
    _productoId =
        l?.productoId ?? widget.productoInicial ?? (widget.productos.length == 1 ? widget.productos.first.id : null);
    _activa = l?.activa ?? true;
    _caducaEn = l?.caducaEn;
    _sinCaducidad = l == null || l.caducaEn == null;
  }

  @override
  void dispose() {
    _titular.dispose();
    _email.dispose();
    _notas.dispose();
    _maxEquipos.dispose();
    super.dispose();
  }

  /// La licencia caduca al final del día elegido (hora local).
  DateTime _finDelDia(DateTime d) => DateTime(d.year, d.month, d.day, 23, 59, 59);

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _caducaEn ?? hoy.add(const Duration(days: 365)),
      firstDate: DateTime(hoy.year - 1),
      lastDate: DateTime(hoy.year + 50),
      helpText: 'Fecha de caducidad',
    );
    if (d != null) setState(() => _caducaEn = _finDelDia(d));
  }

  void _sumar({int dias = 0, int anios = 0}) {
    final base = DateTime.now();
    setState(() {
      _sinCaducidad = false;
      _caducaEn = _finDelDia(DateTime(base.year + anios, base.month, base.day + dias));
    });
  }

  Future<void> _guardar() async {
    setState(() => _erroresCampo = {});
    if (!_formulario.currentState!.validate()) return;
    if (!_sinCaducidad && _caducaEn == null) {
      mostrarMensaje(context, 'Elige la fecha de caducidad o marca "No caduca".', error: true);
      return;
    }
    final datos = DatosLicencia(
      titular: _titular.text.trim(),
      email: _email.text.trim(),
      notas: _notas.text,
      activa: _activa,
      caducaEn: _sinCaducidad ? null : _caducaEn,
      maxEquipos: _maxEquipos.text.trim().isEmpty ? null : int.parse(_maxEquipos.text.trim()),
    );
    setState(() => _guardando = true);
    final api = context.read<Sesion>().api;
    try {
      final r = _editando
          ? await api.actualizarLicencia(widget.licencia!, datos)
          : await api.crearLicencia(_productoId!, datos);
      if (mounted) Navigator.pop(context, r);
    } on ExcepcionApi catch (e) {
      if (!mounted) return;
      setState(() => _erroresCampo = e.campos);
      mostrarError(context, e);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.licencia;
    return AlertDialog(
      title: Text(_editando ? 'Editar licencia' : 'Nueva licencia'),
      content: SizedBox(
        width: 560,
        child: Form(
          key: _formulario,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (l != null) ...[
                  Row(
                    children: [
                      Expanded(child: SelectableText(l.clave, style: estiloMono.copyWith(fontSize: 16))),
                      IconButton(
                        tooltip: 'Copiar clave',
                        onPressed: () => copiar(context, l.clave, que: 'Clave copiada'),
                        icon: const Icon(Icons.copy),
                      ),
                      EtiquetaEstado(l.estado),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _productoId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Producto', border: OutlineInputBorder()),
                  items: [
                    for (final p in widget.productos)
                      DropdownMenuItem(value: p.id, child: Text('${p.nombre}  (${p.codigo})')),
                    if (l != null && !widget.productos.any((p) => p.id == l.productoId))
                      DropdownMenuItem(value: l.productoId, child: Text(l.productoNombre)),
                  ],
                  onChanged: _editando ? null : (v) => setState(() => _productoId = v),
                  validator: (v) => v == null ? 'Elige un producto' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titular,
                  autofocus: !_editando,
                  maxLength: 150,
                  decoration: InputDecoration(
                    labelText: 'Titular (cliente)',
                    border: const OutlineInputBorder(),
                    errorText: _erroresCampo['titular'],
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribe el titular' : null,
                ),
                const SizedBox(height: 4),
                TextFormField(
                  controller: _email,
                  maxLength: 254,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email (opcional)',
                    border: const OutlineInputBorder(),
                    errorText: _erroresCampo['email'],
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Email no válido';
                  },
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Licencia activa'),
                  subtitle: Text(_activa ? 'El producto funcionará' : 'El producto la rechazará'),
                  value: _activa,
                  onChanged: (v) => setState(() => _activa = v),
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('No caduca'),
                  subtitle: const Text('Sin fecha límite'),
                  value: _sinCaducidad,
                  onChanged: (v) => setState(() {
                    _sinCaducidad = v;
                    if (!v && _caducaEn == null) _caducaEn = _finDelDia(DateTime.now().add(const Duration(days: 365)));
                  }),
                ),
                if (!_sinCaducidad)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _elegirFecha,
                        icon: const Icon(Icons.event),
                        label: Text('Caduca el ${soloFecha(_caducaEn, siNula: '…')}'),
                      ),
                      ActionChip(label: const Text('+30 días'), onPressed: () => _sumar(dias: 30)),
                      ActionChip(label: const Text('+3 meses'), onPressed: () => _sumar(dias: 90)),
                      ActionChip(label: const Text('+1 año'), onPressed: () => _sumar(anios: 1)),
                      if (_caducaEn != null && _caducaEn!.isBefore(DateTime.now()))
                        Text(
                          'Fecha ya pasada: quedará caducada',
                          style: TextStyle(color: Theme.of(context).colorScheme.error),
                        ),
                    ],
                  ),
                const Divider(height: 28),
                TextFormField(
                  controller: _maxEquipos,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  decoration: InputDecoration(
                    labelText: 'Máximo de equipos',
                    helperText: 'Vacío = sin límite',
                    border: const OutlineInputBorder(),
                    errorText: _erroresCampo['maxEquipos'],
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return null;
                    final n = int.tryParse(v);
                    return (n == null || n < 1 || n > 100000) ? 'Entre 1 y 100000' : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notas,
                  maxLines: 3,
                  maxLength: 2000,
                  decoration: const InputDecoration(labelText: 'Notas (opcional)', border: OutlineInputBorder()),
                ),
                if (l != null)
                  Text(
                    'Creada el ${fechaHora(l.creadaEn)} · Modificada el ${fechaHora(l.actualizadaEn)}\n'
                    'Última validación: ${fechaHora(l.ultimaValidacion, siNula: 'nunca')} · Equipos: ${l.equipos}',
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _guardando ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Text(_editando ? 'Guardar' : 'Crear licencia'),
        ),
      ],
    );
  }
}
