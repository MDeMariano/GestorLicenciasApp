import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

/// Equipos en los que se ha validado la licencia, con opción de liberarlos.
Future<void> mostrarDialogoEquipos(BuildContext context, Licencia licencia) {
  return showDialog<void>(context: context, builder: (_) => _DialogoEquipos(licencia));
}

class _DialogoEquipos extends StatefulWidget {
  const _DialogoEquipos(this.licencia);

  final Licencia licencia;

  @override
  State<_DialogoEquipos> createState() => _DialogoEquiposState();
}

class _DialogoEquiposState extends State<_DialogoEquipos> {
  List<Equipo>? _equipos;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final e = await context.read<Sesion>().api.equipos(widget.licencia.id);
      if (!mounted) return;
      setState(() {
        _equipos = e;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _liberar(Equipo e) async {
    final ok = await confirmar(
      context,
      titulo: 'Liberar equipo',
      mensaje:
          'El equipo "${e.nombreEquipo ?? e.huella}" dejará de contar para el límite. '
          'Si vuelve a validar, ocupará otra vez un hueco.',
      aceptar: 'Liberar',
    );
    if (!ok || !mounted) return;
    try {
      await context.read<Sesion>().api.liberarEquipo(widget.licencia.id, e.id);
      _cargar();
    } catch (err) {
      if (mounted) mostrarError(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.licencia;
    final Widget contenido;
    if (_error != null) {
      contenido = VistaError(error: _error!, reintentar: _cargar);
    } else if (_equipos == null) {
      contenido = const Center(child: CircularProgressIndicator());
    } else if (_equipos!.isEmpty) {
      contenido = const Center(child: Text('Esta licencia todavía no se ha usado en ningún equipo.'));
    } else {
      contenido = ListView.separated(
        itemCount: _equipos!.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final e = _equipos![i];
          return ListTile(
            leading: const Icon(Icons.computer),
            title: Text(e.nombreEquipo ?? 'Equipo sin nombre'),
            subtitle: Text(
              'Huella ${e.huella}…  ·  IP ${e.ip ?? '—'}\n'
              'Primera vez: ${fechaHora(e.primeraVez)}  ·  Última: ${fechaHora(e.ultimaVez)}',
            ),
            isThreeLine: true,
            trailing: IconButton(
              tooltip: 'Liberar equipo',
              onPressed: () => _liberar(e),
              icon: const Icon(Icons.link_off),
            ),
          );
        },
      );
    }
    return AlertDialog(
      title: Text('Equipos · ${l.titular}'),
      content: SizedBox(
        width: 620,
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${_equipos?.length ?? l.equipos} de ${l.maxEquipos ?? 'ilimitados'} equipos'),
            const SizedBox(height: 8),
            Expanded(child: contenido),
          ],
        ),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
    );
  }
}
