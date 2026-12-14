import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'api.dart';
import 'config.dart';
import 'donnees/depot.dart';
import 'donnees/depot_local.dart';
import 'screens/operations_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  depot = await _choisirDepot();
  runApp(const ReservesApp());
}

/// Mobile : hors ligne (base locale synchronisée). Web et bureau : en ligne, directement sur l'API.
Future<Depot> _choisirDepot() async {
  final mobile =
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  if (!mobile || modeDonnees == 'enligne') return Api.instance;
  final dossier = p.join((await getApplicationDocumentsDirectory()).path, 'reserves_amo');
  final local = await DepotLocal.ouvrir(dossier: dossier);
  local.synchro.demarrer();
  return local;
}

class ReservesApp extends StatefulWidget {
  const ReservesApp({super.key});
  @override
  State<ReservesApp> createState() => _ReservesAppState();
}

class _ReservesAppState extends State<ReservesApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Au retour dans l'application, on tente une synchronisation.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final d = depot;
    if (state == AppLifecycleState.resumed && d is DepotLocal) d.synchro.synchroniser();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Réserves AMO',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF334E68),
      useMaterial3: true,
      cardTheme: const CardThemeData(margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
    ),
    locale: const Locale('fr', 'FR'),
    supportedLocales: const [Locale('fr', 'FR')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: const OperationsScreen(),
  );
}
