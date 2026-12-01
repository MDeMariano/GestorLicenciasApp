import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/modelos.dart';
import '../estado/sesion.dart';
import '../util/comun.dart';

class PantallaAuditoria extends StatefulWidget {
  const PantallaAuditoria({super.key});

  @override
  State<PantallaAuditoria> createState() => _PantallaAuditoriaState();
}

class _PantallaAuditoriaState extends State<PantallaAuditoria> {
  Pagina<RegistroAuditoria>? _resultado;
  Object? _error;
  bool _cargando = true;
  int _pagina = 0;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar({int? pagina}) async {
    setState(() {
      _cargando = true;
      if (pagina != null) _pagina = pagina;
    });
    try {
      final r = await context.read<Sesion>().api.auditoria(pagina: _pagina);
      if (!mounted) return;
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

  (IconData, Color) _icono(String accion) {
    if (accion.contains('FALLIDO') || accion.contains('BLOQUEADO') || accion.contains('LIMITADO')) {
      return (Icons.warning_amber, Colors.orange.shade800);
    }
    if (accion.contains('BORRAD')) return (Icons.delete_outline, Colors.red.shade700);
    if (accion.startsWith('LOGIN') || accion == 'LOGOUT') return (Icons.login, Colors.blue.shade700);
    if (accion.contains('2FA') || accion.contains('CONTRASENA')) return (Icons.shield_outlined, Colors.purple);
    return (Icons.edit_note, Colors.green.shade700);
  }

  @override
  Widget build(BuildContext context) {
    final r = _resultado;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cabecera(
          titulo: 'Auditoría',
          subtitulo: 'Inicios de sesión, intentos fallidos y cambios',
          acciones: [IconButton(tooltip: 'Recargar', onPressed: () => _cargar(), icon: const Icon(Icons.refresh))],
        ),
        if (_cargando) const LinearProgressIndicator(minHeight: 2) else const SizedBox(height: 2),
        Expanded(
          child: _error != null && r == null
              ? VistaError(error: _error!, reintentar: _cargar)
              : r == null
              ? const SizedBox()
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: r.contenido.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final a = r.contenido[i];
                    final (icono, color) = _icono(a.accion);
                    return ListTile(
                      dense: true,
                      leading: Icon(icono, color: color),
                      title: Text(
                        a.accion
                            .replaceAll('_', ' ')
                            .toLowerCase()
                            .replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()),
                      ),
                      subtitle: a.detalle == null ? null : Text(a.detalle!),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(fechaHora(a.fecha)),
                          Text(
                            '${a.usuario ?? '—'} · ${a.ip ?? '—'}',
                            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        if (r != null)
          Paginador(
            pagina: r.pagina,
            totalPaginas: r.totalPaginas,
            total: r.total,
            irA: (p) => _cargar(pagina: p),
          ),
      ],
    );
  }
}
