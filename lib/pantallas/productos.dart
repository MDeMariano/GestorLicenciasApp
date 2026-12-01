import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/cliente_api.dart';
import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

class PantallaProductos extends StatefulWidget {
  const PantallaProductos({super.key});

  @override
  State<PantallaProductos> createState() => _PantallaProductosState();
}

class _PantallaProductosState extends State<PantallaProductos> {
  List<Producto>? _productos;
  Object? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _cargando = true);
    try {
      final p = await context.read<Sesion>().api.productos();
      if (!mounted) return;
      setState(() {
        _productos = p;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _editar([Producto? p]) async {
    final r = await showDialog<Producto>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DialogoProducto(producto: p),
    );
    if (r == null || !mounted) return;
    mostrarMensaje(context, p == null ? 'Producto creado' : 'Producto guardado');
    _cargar();
    if (p == null) _verClave(r);
  }

  Future<void> _borrar(Producto p) async {
    final ok = await confirmar(
      context,
      titulo: 'Borrar producto',
      mensaje: 'Se borrará "${p.nombre}" y su par de claves de firma. Esta acción no se puede deshacer.',
      aceptar: 'Borrar',
      peligroso: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Sesion>().api.borrarProducto(p.id);
      if (!mounted) return;
      mostrarMensaje(context, 'Producto borrado');
      _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  Future<void> _verClave(Producto p) async {
    try {
      final c = await context.read<Sesion>().api.clavePublica(p.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _DialogoClavePublica(producto: p, clave: c),
      );
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lista = _productos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cabecera(
          titulo: 'Productos',
          subtitulo: 'Cada producto tiene su propio par de claves para firmar las validaciones',
          acciones: [
            IconButton(tooltip: 'Recargar', onPressed: _cargar, icon: const Icon(Icons.refresh)),
            FilledButton.icon(
              onPressed: () => _editar(),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo producto'),
            ),
          ],
        ),
        if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
        Expanded(
          child: _error != null && lista == null
              ? VistaError(error: _error!, reintentar: _cargar)
              : lista == null
              ? const SizedBox()
              : lista.isEmpty
              ? const Center(child: Text('Todavía no hay productos. Crea el primero.'))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: lista.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _tarjeta(lista[i]),
                ),
        ),
      ],
    );
  }

  Widget _tarjeta(Producto p) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: const CircleAvatar(child: Icon(Icons.inventory_2)),
        title: Row(
          children: [
            Flexible(
              child: Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Chip(
              label: Text(p.codigo, style: estiloMono.copyWith(fontSize: 12)),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
        subtitle: Text(
          [
            if (p.descripcion != null) p.descripcion!,
            '${p.licencias} ${p.licencias == 1 ? 'licencia' : 'licencias'} · creado el ${soloFecha(p.creadoEn)}',
          ].join('\n'),
        ),
        isThreeLine: p.descripcion != null,
        trailing: Wrap(
          spacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: () => _verClave(p),
              icon: const Icon(Icons.key, size: 18),
              label: const Text('Clave pública'),
            ),
            IconButton(tooltip: 'Editar', onPressed: () => _editar(p), icon: const Icon(Icons.edit)),
            IconButton(
              tooltip: p.licencias > 0 ? 'Tiene licencias: bórralas antes' : 'Borrar',
              onPressed: p.licencias > 0 ? null : () => _borrar(p),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }
}

class _DialogoProducto extends StatefulWidget {
  const _DialogoProducto({this.producto});

  final Producto? producto;

  @override
  State<_DialogoProducto> createState() => _DialogoProductoState();
}

class _DialogoProductoState extends State<_DialogoProducto> {
  final _formulario = GlobalKey<FormState>();
  late final _codigo = TextEditingController(text: widget.producto?.codigo ?? '');
  late final _nombre = TextEditingController(text: widget.producto?.nombre ?? '');
  late final _descripcion = TextEditingController(text: widget.producto?.descripcion ?? '');
  bool _guardando = false;

  @override
  void dispose() {
    _codigo.dispose();
    _nombre.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formulario.currentState!.validate()) return;
    setState(() => _guardando = true);
    final api = context.read<Sesion>().api;
    final desc = _descripcion.text.trim().isEmpty ? null : _descripcion.text.trim();
    try {
      final p = widget.producto == null
          ? await api.crearProducto(_codigo.text.trim().toUpperCase(), _nombre.text.trim(), desc)
          : await api.actualizarProducto(widget.producto!, _nombre.text.trim(), desc);
      if (mounted) Navigator.pop(context, p);
    } on ExcepcionApi catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nuevo = widget.producto == null;
    return AlertDialog(
      title: Text(nuevo ? 'Nuevo producto' : 'Editar producto'),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formulario,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _codigo,
                enabled: nuevo,
                autofocus: nuevo,
                maxLength: 40,
                textCapitalization: TextCapitalization.characters,
                style: estiloMono,
                decoration: InputDecoration(
                  labelText: 'Código',
                  hintText: 'MI-PRODUCTO',
                  helperText: nuevo ? 'Lo usa el producto al validar. No se puede cambiar después.' : null,
                  border: const OutlineInputBorder(),
                ),
                validator: (v) => RegExp(r'^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'De 2 a 40 caracteres: letras, números, guion o guion bajo',
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nombre,
                autofocus: !nuevo,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Escribe el nombre' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descripcion,
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(labelText: 'Descripción (opcional)', border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _guardando ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _guardando ? null : _guardar, child: Text(nuevo ? 'Crear' : 'Guardar')),
      ],
    );
  }
}

class _DialogoClavePublica extends StatelessWidget {
  const _DialogoClavePublica({required this.producto, required this.clave});

  final Producto producto;
  final ClavePublica clave;

  Widget _bloque(BuildContext context, String titulo, String valor, String ayuda) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleSmall)),
              TextButton.icon(
                onPressed: () => copiar(context, valor, que: titulo),
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copiar'),
              ),
            ],
          ),
          Text(ayuda, style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(6),
            ),
            child: SelectableText(valor.trim(), style: estiloMono.copyWith(fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Clave pública · ${producto.nombre}'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Incrusta esta clave en el producto para verificar las respuestas del servidor. '
                'Es pública: no pasa nada si alguien la ve. La clave privada nunca sale del servidor.',
              ),
              const SizedBox(height: 16),
              _bloque(context, 'Código del producto', clave.codigo, 'Se envía en cada validación.'),
              _bloque(context, 'PEM', clave.pem, 'Java, C#, Python, OpenSSL…'),
              _bloque(
                context,
                'Clave bruta (Base64, 32 bytes)',
                clave.brutaBase64,
                'Para librerías como "cryptography" de Dart o libsodium.',
              ),
            ],
          ),
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
    );
  }
}
