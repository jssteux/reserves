import 'package:flutter/material.dart';

import '../models.dart';
import 'plans_tab.dart';
import 'pv_tab.dart';
import 'reserve_form_screen.dart';
import 'reserves_tab.dart';
import 'synchro_screen.dart';
import 'tableau_de_bord_tab.dart';

/// Écran d'une opération : tableau de bord, réserves et PV de réception.
class OperationScreen extends StatefulWidget {
  final Operation operation;
  final int ongletInitial;
  const OperationScreen({super.key, required this.operation, this.ongletInitial = 0});
  @override
  State<OperationScreen> createState() => _OperationScreenState();
}

class _OperationScreenState extends State<OperationScreen> {
  late int _onglet = widget.ongletInitial;
  final _filtres = FiltresReserves();
  int _version = 0;

  void _rafraichir() => setState(() => _version++);

  void _voirReserves(void Function(FiltresReserves) appliquer) {
    setState(() {
      final f = FiltresReserves();
      appliquer(f);
      _filtres
        ..lotId = f.lotId
        ..entrepriseId = f.entrepriseId
        ..statuts = f.statuts
        ..phase = f.phase
        ..enRetard = f.enRetard
        ..nonSoldees = f.nonSoldees
        ..q = '';
      _onglet = 1;
      _version++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final op = widget.operation;
    final onglets = [
      TableauDeBordTab(key: ValueKey('tdb$_version'), operationId: op.id, voirReserves: _voirReserves),
      ReservesTab(key: ValueKey('res$_version'), operationId: op.id, filtres: _filtres, onChange: _rafraichir),
      PlansTab(key: ValueKey('plans$_version'), operationId: op.id),
      PvTab(key: ValueKey('pv$_version'), operationId: op.id),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(op.nom, overflow: TextOverflow.ellipsis),
        actions: const [IndicateurSynchro()],
      ),
      body: onglets[_onglet],
      floatingActionButton: _onglet >= 2
          ? null
          : FloatingActionButton.extended(
              icon: const Icon(Icons.add_a_photo),
              label: const Text('Réserve'),
              onPressed: () async {
                final cree = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => ReserveFormScreen(operationId: op.id)),
                );
                if (cree == true) _rafraichir();
              },
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: (i) => setState(() {
          _onglet = i;
          _version++;
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Tableau de bord'),
          NavigationDestination(icon: Icon(Icons.checklist), label: 'Réserves'),
          NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Plans'),
          NavigationDestination(icon: Icon(Icons.description_outlined), label: 'PV'),
        ],
      ),
    );
  }
}
