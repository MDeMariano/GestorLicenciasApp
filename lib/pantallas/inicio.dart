import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/sesion.dart';
import '../util/comun.dart';
import 'auditoria.dart';
import 'cuenta.dart';
import 'licencias.dart';
import 'productos.dart';

/// Estructura principal: menú lateral y la sección elegida.
class PantallaInicio extends StatefulWidget {
  const PantallaInicio({super.key});

  @override
  State<PantallaInicio> createState() => _PantallaInicioState();
}

class _PantallaInicioState extends State<PantallaInicio> {
  int _seccion = 0;

  static const _secciones = [
    (Icons.vpn_key_outlined, Icons.vpn_key, 'Licencias'),
    (Icons.inventory_2_outlined, Icons.inventory_2, 'Productos'),
    (Icons.history_outlined, Icons.history, 'Auditoría'),
    (Icons.manage_accounts_outlined, Icons.manage_accounts, 'Mi cuenta'),
  ];

  Future<void> _salir() async {
    final ok = await confirmar(
      context,
      titulo: 'Cerrar sesión',
      mensaje: '¿Quieres cerrar la sesión?',
      aceptar: 'Salir',
    );
    if (ok && mounted) await context.read<Sesion>().cerrarSesion();
  }

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    final cuerpo = switch (_seccion) {
      0 => const PantallaLicencias(),
      1 => const PantallaProductos(),
      2 => const PantallaAuditoria(),
      _ => const PantallaCuenta(),
    };
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _seccion,
            onDestinationSelected: (i) => setState(() => _seccion = i),
            labelType: NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Image.asset('assets/icono/icono.png', width: 40, height: 40, filterQuality: FilterQuality.medium),
            ),
            trailing: Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: 'Sesión iniciada como ${sesion.usuario}',
                        child: CircleAvatar(
                          radius: 16,
                          child: Text((sesion.usuario ?? '?').substring(0, 1).toUpperCase()),
                        ),
                      ),
                      const SizedBox(height: 8),
                      IconButton(tooltip: 'Cerrar sesión', onPressed: _salir, icon: const Icon(Icons.logout)),
                    ],
                  ),
                ),
              ),
            ),
            destinations: [
              for (final (icono, iconoSel, texto) in _secciones)
                NavigationRailDestination(icon: Icon(icono), selectedIcon: Icon(iconoSel), label: Text(texto)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: cuerpo),
        ],
      ),
    );
  }
}
