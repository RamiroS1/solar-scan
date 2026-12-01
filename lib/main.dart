import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'catalog/catalog_codec.dart';
import 'core.dart';
import 'data/app_database.dart';
import 'painters.dart';
import 'screens/projects.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    applyCatalogJson(await rootBundle.loadString('assets/data/catalog.json'));
  } catch (_) {}
  final database = AppDatabase.defaults();
  final stored = await database.loadProjects();
  runApp(SolarScanApp(
    state: AppState(database: database, restored: stored),
  ));
}

class SolarScanApp extends StatefulWidget {
  final AppState state;
  const SolarScanApp({super.key, required this.state});
  @override
  State<SolarScanApp> createState() => _SolarScanAppState();
}

class _SolarScanAppState extends State<SolarScanApp> {
  @override
  void dispose() {
    widget.state.database?.close();
    widget.state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Store(
      state: widget.state,
      child: MaterialApp(
        title: 'SolarScan',
        debugShowCheckedModeBanner: false,
        theme: T.theme(),
        home: const SplashScreen(),
      ),
    );
  }
}
