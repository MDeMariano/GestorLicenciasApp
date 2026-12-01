import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';
import 'dialogo_licencia.dart';
import 'dialogo_equipos.dart';

class PantallaLicencias extends StatefulWidget {
  const PantallaLicencias({super.key});

  @override
  State<PantallaLicencias> createState() => _PantallaLicenciasState();
}

class _PantallaLicenciasState extends State<PantallaLicencias> {
  final _buscar = TextEditingController();
  Timer? _retardo;

  List<Producto> _productos = [];
  String? _productoId;
  EstadoLicencia? _estado;
  int _pagina = 0;

  Pagina<Licencia>? _resultado;
  Object? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargarProductos();
    _cargar();
  }

  @override
  void dispose() {
    _retardo?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  Future<void> _cargarProductos() async {
    try {
      final p = await context.read<Sesion>().api.productos();
      if (mounted) setState(() => _productos = p);
    } catch (_) {
      // el error se verá al cargar las licencias
    }
  }

  Future<void> _cargar({int? pagina}) async {
    setState(() {
      _cargando = true;
      if (pagina != null) _pagina = pagina;
    });
    try {
      final r = await context.read<Sesion>().api.licencias(
        productoId: _productoId,
        estado: _estado,
        texto: _buscar.text,
        pagina: _pagina,
      );
      if (!mounted) return;
      // si al borrar se queda vacía una página que no es la primera, retrocede
      if (r.contenido.isEmpty && _pagina > 0) return await _cargar(pagina: _pagina - 1);
      setState(() {
        _resultado = r;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _alEscribir(String _) {
    _retardo?.cancel();
    _retardo = Timer(const Duration(milliseconds: 400), () => _cargar(pagina: 0));
  }

  Future<void> _nueva() async {
    if (_productos.isEmpty) {
      await _cargarProductos();
      if (!mounted) return;
      if (_productos.isEmpty) {
        mostrarMensaje(context, 'Primero crea un producto en la sección Productos.', error: true);
        return;
      }
    }
    final creada = await mostrarDialogoLicencia(context, productos: _productos, productoInicial: _productoId);
    if (creada != null && mounted) {
      await _cargar(pagina: 0);
      if (mounted) await _mostrarClaveNueva(creada);
    }
  }

  Future<void> _mostrarClaveNueva(Licencia l) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 40),
        title: const Text('Licencia creada'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${l.productoNombre} · ${l.titular}'),
            const SizedBox(height: 16),
            SelectableText(l.clave, style: estiloMono.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => copiar(ctx, l.clave, que: 'Clave copiada'),
            icon: const Icon(Icons.copy),
            label: const Text('Copiar clave'),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }

  Future<void> _editar(Licencia l) async {
    final r = await mostrarDialogoLicencia(context, productos: _productos, licencia: l);
    if (r != null && mounted) {
      mostrarMensaje(context, 'Licencia guardada');
      _cargar();
    }
  }

  Future<void> _cambiarActiva(Licencia l) async {
    try {
      await context.read<Sesion>().api.actualizarLicencia(l, DatosLicencia.de(l).conActiva(!l.activa));
      if (!mounted) return;
      mostrarMensaje(context, l.activa ? 'Licencia desactivada' : 'Licencia activada');
      _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
      _cargar();
    }
  }

  Future<void> _regenerar(Licencia l) async {
    final ok = await confirmar(
      context,
      titulo: 'Regenerar clave',
      mensaje:
          'Se generará una clave nueva para "${l.titular}". La clave actual dejará de funcionar '
          'y se liberarán todos sus equipos. ¿Continuar?',
      aceptar: 'Regenerar',
      peligroso: true,
    );
    if (!ok || !mounted) return;
    try {
      final nueva = await context.read<Sesion>().api.regenerarClave(l.id);
      if (!mounted) return;
      await _cargar();
      if (mounted) await _mostrarClaveNueva(nueva);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  Future<void> _borrar(Licencia l) async {
    final ok = await confirmar(
      context,
      titulo: 'Borrar licencia',
      mensaje:
          'Se borrará la licencia de "${l.titular}" (${l.productoNombre}) y dejará de funcionar. '
          'Esta acción no se puede deshacer.',
      aceptar: 'Borrar',
      peligroso: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Sesion>().api.borrarLicencia(l.id);
      if (!mounted) return;
      mostrarMensaje(context, 'Licencia borrada');
      _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cabecera(
          titulo: 'Licencias',
          subtitulo: 'Crea, modifica, activa o borra las licencias de tus productos',
          acciones: [
            IconButton(tooltip: 'Recargar', onPressed: () => _cargar(), icon: const Icon(Icons.refresh)),
            FilledButton.icon(onPressed: _nueva, icon: const Icon(Icons.add), label: const Text('Nueva licencia')),
          ],
        ),
        _filtros(),
        if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
        Expanded(child: _cuerpo()),
        if (_resultado != null)
          Paginador(
            pagina: _resultado!.pagina,
            totalPaginas: _resultado!.totalPaginas,
            total: _resultado!.total,
            irA: (p) => _cargar(pagina: p),
          ),
      ],
    );
  }

  Widget _filtros() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 320,
            child: TextField(
              controller: _buscar,
              onChanged: _alEscribir,
              decoration: InputDecoration(
                isDense: true,
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                hintText: 'Titular, email, notas o clave',
                suffixIcon: _buscar.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _buscar.clear();
                          _cargar(pagina: 0);
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<String?>(
              initialValue: _productoId,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), labelText: 'Producto'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todos')),
                for (final p in _productos)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(p.nombre, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) {
                _productoId = v;
                _cargar(pagina: 0);
              },
            ),
          ),
          SegmentedButton<EstadoLicencia?>(
            showSelectedIcon: false,
            segments: [
              const ButtonSegment(value: null, label: Text('Todas')),
              for (final e in EstadoLicencia.values) ButtonSegment(value: e, label: Text('${e.texto}s')),
            ],
            selected: {_estado},
            onSelectionChanged: (s) {
              _estado = s.first;
              _cargar(pagina: 0);
            },
          ),
        ],
      ),
    );
  }

  Widget _cuerpo() {
    if (_error != null && _resultado == null) {
      return VistaError(error: _error!, reintentar: _cargar);
    }
    final r = _resultado;
    if (r == null) return const SizedBox();
    if (r.contenido.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.key_off_outlined, size: 48, color: Theme.of(context).hintColor),
            const SizedBox(height: 8),
            const Text('No hay licencias con estos filtros'),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, limites) => SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: limites.maxWidth),
            child: DataTable(
              showCheckboxColumn: false,
              columnSpacing: 28,
              horizontalMargin: 24,
              headingRowHeight: 40,
              dataRowMinHeight: 52,
              dataRowMaxHeight: 60,
              columns: const [
                DataColumn(label: Text('Clave')),
                DataColumn(label: Text('Producto')),
                DataColumn(label: Text('Titular')),
                DataColumn(label: Text('Estado')),
                DataColumn(label: Text('Caduca')),
                DataColumn(label: Text('Equipos'), numeric: true),
                DataColumn(label: Text('')),
              ],
              rows: [for (final l in r.contenido) _fila(l)],
            ),
          ),
        ),
      ),
    );
  }

  DataRow _fila(Licencia l) {
    final pista = Theme.of(context).hintColor;
    return DataRow(
      onSelectChanged: (_) => _editar(l),
      cells: [
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.clave, style: estiloMono.copyWith(fontSize: 13)),
              IconButton(
                tooltip: 'Copiar clave',
                iconSize: 18,
                onPressed: () => copiar(context, l.clave, que: 'Clave copiada'),
                icon: const Icon(Icons.copy),
              ),
            ],
          ),
        ),
        DataCell(Tooltip(message: l.productoCodigo, child: Text(l.productoNombre))),
        DataCell(
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.titular),
              if (l.email != null) Text(l.email!, style: TextStyle(fontSize: 12, color: pista)),
            ],
          ),
        ),
        DataCell(EtiquetaEstado(l.estado)),
        DataCell(
          Text(
            l.caducaEn == null ? 'Nunca' : soloFecha(l.caducaEn),
            style: l.caducaEn == null ? TextStyle(color: pista) : null,
          ),
        ),
        DataCell(
          Tooltip(
            message: 'Última validación: ${fechaHora(l.ultimaValidacion, siNula: 'nunca')}',
            child: Text('${l.equipos} / ${l.maxEquipos ?? '∞'}'),
          ),
        ),
        DataCell(
          PopupMenuButton<String>(
            tooltip: 'Acciones',
            onSelected: (accion) => switch (accion) {
              'editar' => _editar(l),
              'activa' => _cambiarActiva(l),
              'equipos' => mostrarDialogoEquipos(context, l).then((_) => _cargar()),
              'copiar' => copiar(context, l.clave, que: 'Clave copiada'),
              'regenerar' => _regenerar(l),
              'borrar' => _borrar(l),
              _ => null,
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'editar',
                child: ListTile(leading: Icon(Icons.edit), title: Text('Editar')),
              ),
              PopupMenuItem(
                value: 'activa',
                child: ListTile(
                  leading: Icon(l.activa ? Icons.pause_circle_outline : Icons.play_circle_outline),
                  title: Text(l.activa ? 'Desactivar' : 'Activar'),
                ),
              ),
              const PopupMenuItem(
                value: 'equipos',
                child: ListTile(leading: Icon(Icons.computer), title: Text('Equipos')),
              ),
              const PopupMenuItem(
                value: 'copiar',
                child: ListTile(leading: Icon(Icons.copy), title: Text('Copiar clave')),
              ),
              const PopupMenuItem(
                value: 'regenerar',
                child: ListTile(leading: Icon(Icons.autorenew), title: Text('Regenerar clave')),
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'borrar',
                child: ListTile(
                  leading: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.error),
                  title: Text('Borrar', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
