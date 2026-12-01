import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../api/modelos.dart';

final _fechaHora = DateFormat('dd/MM/yyyy HH:mm', 'es');
final _fecha = DateFormat('dd/MM/yyyy', 'es');

String fechaHora(DateTime? d, {String siNula = '—'}) => d == null ? siNula : _fechaHora.format(d);

String soloFecha(DateTime? d, {String siNula = '—'}) => d == null ? siNula : _fecha.format(d);

void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Theme.of(context).colorScheme.error : null,
        behavior: SnackBarBehavior.floating,
        width: 560,
        duration: Duration(seconds: error ? 6 : 3),
      ),
    );
}

void mostrarError(BuildContext context, Object e) => mostrarMensaje(context, e.toString(), error: true);

Future<void> copiar(BuildContext context, String texto, {String que = 'Copiado'}) async {
  await Clipboard.setData(ClipboardData(text: texto));
  if (context.mounted) mostrarMensaje(context, '$que al portapapeles');
}

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String aceptar = 'Aceptar',
  bool peligroso = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titulo),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: Text(mensaje)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
        FilledButton(
          style: peligroso ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(aceptar),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Etiqueta de color con el estado de una licencia.
class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.estado, {super.key});

  final EstadoLicencia estado;

  @override
  Widget build(BuildContext context) {
    final (color, icono) = switch (estado) {
      EstadoLicencia.activa => (Colors.green.shade700, Icons.check_circle),
      EstadoLicencia.inactiva => (Colors.grey.shade600, Icons.pause_circle),
      EstadoLicencia.caducada => (Colors.orange.shade800, Icons.schedule),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            estado.texto,
            style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// Texto en letra monoespaciada (claves).
const estiloMono = TextStyle(fontFamily: 'monospace', fontFamilyFallback: ['Consolas', 'Menlo', 'Courier New']);

/// Cabecera de las pantallas principales.
class Cabecera extends StatelessWidget {
  const Cabecera({super.key, required this.titulo, this.subtitulo, this.acciones = const []});

  final String titulo;
  final String? subtitulo;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
                if (subtitulo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitulo!, style: t.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
                  ),
              ],
            ),
          ),
          ...acciones.expand((a) => [const SizedBox(width: 8), a]),
        ],
      ),
    );
  }
}

/// Barra de paginación sencilla.
class Paginador extends StatelessWidget {
  const Paginador({
    super.key,
    required this.pagina,
    required this.totalPaginas,
    required this.total,
    required this.irA,
  });

  final int pagina;
  final int totalPaginas;
  final int total;
  final ValueChanged<int> irA;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        children: [
          Text('$total ${total == 1 ? 'resultado' : 'resultados'}'),
          const Spacer(),
          IconButton(
            tooltip: 'Página anterior',
            onPressed: pagina > 0 ? () => irA(pagina - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          Text('Página ${totalPaginas == 0 ? 0 : pagina + 1} de $totalPaginas'),
          IconButton(
            tooltip: 'Página siguiente',
            onPressed: pagina + 1 < totalPaginas ? () => irA(pagina + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      ),
    );
  }
}

/// Vista para cuando una carga falla.
class VistaError extends StatelessWidget {
  const VistaError({super.key, required this.error, required this.reintentar});

  final Object error;
  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off, size: 48, color: Theme.of(context).colorScheme.error),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Text(error.toString(), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: reintentar, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
        ],
      ),
    );
  }
}
