import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:window_manager/window_manager.dart';

import 'estado/sesion.dart';
import 'pantallas/configuracion_servidor.dart';
import 'pantallas/inicio.dart';
import 'pantallas/login.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(title: 'Gestor de Licencias', size: Size(1280, 800), minimumSize: Size(960, 640), center: true),
    () async {
      await windowManager.show();
      await windowManager.focus();
    },
  );
  runApp(ChangeNotifierProvider(create: (_) => Sesion()..cargar(), child: const AppGestorLicencias()));
}

class AppGestorLicencias extends StatelessWidget {
  const AppGestorLicencias({super.key});

  @override
  Widget build(BuildContext context) {
    const semilla = Color(0xFF1E5AA8);
    return MaterialApp(
      title: 'Gestor de Licencias',
      debugShowCheckedModeBanner: false,
      locale: const Locale('es', 'ES'),
      supportedLocales: const [Locale('es', 'ES')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: semilla),
        visualDensity: VisualDensity.compact,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: semilla, brightness: Brightness.dark),
        visualDensity: VisualDensity.compact,
      ),
      home: const Raiz(),
    );
  }
}

/// Decide qué pantalla mostrar según el estado de la sesión.
class Raiz extends StatelessWidget {
  const Raiz({super.key});

  @override
  Widget build(BuildContext context) {
    final sesion = context.watch<Sesion>();
    if (!sesion.cargada) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!sesion.configurada) return const PantallaConfiguracionServidor();
    if (!sesion.conectado) return const PantallaLogin();
    return const PantallaInicio();
  }
}
