import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account_scope.dart';
import 'catalog/catalog_codec.dart';
import 'core.dart';
import 'data/app_database.dart';
import 'data/http_account.dart';
import 'domain/account_client.dart';
import 'painters.dart';
import 'screens/projects.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    applyCatalogJson(await rootBundle.loadString('assets/data/catalog.json'));
  } catch (_) {}
  final database = AppDatabase.defaults();
  final stored = await database.loadProjects();
  final accounts = AccountController(
    client: AccountClient(
      baseUrl: AccountClient.urlFromEnv,
      apiKey: AccountClient.keyFromEnv,
      send: httpAccountSend,
    ),
    store: FileAccountSessionStore(),
  );
  if (accounts.configured) accounts.restore();
  runApp(SolarScanApp(
    state: AppState(database: database, restored: stored),
    accounts: accounts,
  ));
}

class SolarScanApp extends StatefulWidget {
  final AppState state;
  final AccountController accounts;
  const SolarScanApp({
    super.key,
    required this.state,
    required this.accounts,
  });
  @override
  State<SolarScanApp> createState() => _SolarScanAppState();
}

class _SolarScanAppState extends State<SolarScanApp> {
  @override
  void dispose() {
    widget.state.database?.close();
    widget.state.dispose();
    widget.accounts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AccountScope(
      controller: widget.accounts,
      child: Store(
        state: widget.state,
        child: MaterialApp(
          title: 'SolarScan',
          debugShowCheckedModeBanner: false,
          theme: T.theme(),
          home: const SplashScreen(),
        ),
      ),
    );
  }
}
