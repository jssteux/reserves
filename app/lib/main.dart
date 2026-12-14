import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/operations_screen.dart';

void main() => runApp(const ReservesApp());

class ReservesApp extends StatelessWidget {
  const ReservesApp({super.key});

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
