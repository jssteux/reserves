import 'package:flutter/material.dart';

import '../donnees/depot.dart';
import '../models.dart';
import '../widgets.dart';

class TableauDeBordTab extends StatefulWidget {
  final int operationId;
  final void Function(void Function(FiltresReserves)) voirReserves;
  const TableauDeBordTab({super.key, required this.operationId, required this.voirReserves});
  @override
  State<TableauDeBordTab> createState() => _TableauDeBordTabState();
}

class _TableauDeBordTabState extends State<TableauDeBordTab> {
  late Future<TableauDeBord> _future;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = depot.tableauDeBord(widget.operationId);
  });

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () async => _charger(),
    child: Chargement<TableauDeBord>(
      future: _future,
      onRetry: _charger,
      builder: (context, tdb) => ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          _synthese(tdb.operation),
          _section(
            'Avancement par lot',
            tdb.parLot,
            (l) =>
                (f) => f.lotId = l.id,
          ),
          _section(
            'Avancement par entreprise',
            tdb.parEntreprise,
            (l) =>
                (f) => f.entrepriseId = l.id,
          ),
        ],
      ),
    ),
  );

  Widget _synthese(Operation op) {
    final c = op.compteurs;
    final joursGpa = op.finGpa?.difference(DateTime.now()).inDays;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (op.adresse != null) Text(op.adresse!),
            if (op.maitreOuvrage != null) Text('MOA : ${op.maitreOuvrage}'),
            const SizedBox(height: 8),
            if (op.dateReception != null)
              Text(
                'Réception le ${formatJour(op.dateReception)} · GPA jusqu\'au ${formatJour(op.finGpa)}'
                '${joursGpa != null && joursGpa >= 0 ? ' (J-$joursGpa)' : ' (échue)'}',
              )
            else
              const Text('Réception non prononcée'),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _cliquable(Compteur('Total', c.total, Colors.blueGrey), (f) {}),
                _cliquable(Compteur('Non soldées', c.nonSoldees, Colors.orange.shade800), (f) => f.nonSoldees = true),
                _cliquable(Compteur('En retard', c.enRetard, Colors.red.shade700), (f) => f.enRetard = true),
                _cliquable(Compteur('À valider', c.aValider, Colors.blue.shade700), (f) => f.statuts = {Statut.LEVEE}),
              ],
            ),
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: c.avancement, minHeight: 8),
            ),
            const SizedBox(height: 4),
            Text('${(c.avancement * 100).round()} % des réserves levées et validées'),
          ],
        ),
      ),
    );
  }

  Widget _cliquable(Widget child, void Function(FiltresReserves) filtre) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: () => widget.voirReserves(filtre),
    child: Padding(padding: const EdgeInsets.all(6), child: child),
  );

  Widget _section(
    String titre,
    List<LigneAvancement> lignes,
    void Function(FiltresReserves) Function(LigneAvancement) filtre,
  ) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(titre, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final l in lignes)
            ListTile(
              onTap: () => widget.voirReserves(filtre(l)),
              title: Text(l.libelle),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  LinearProgressIndicator(value: l.total == 0 ? 1 : l.validees / l.total),
                  const SizedBox(height: 4),
                  Text('${l.validees}/${l.total} validées · ${l.aValider} à valider'),
                ],
              ),
              trailing: Wrap(
                spacing: 6,
                children: [
                  if (l.nonSoldees > 0) Pastille('${l.nonSoldees}', Colors.orange.shade800, icone: Icons.flag),
                  if (l.enRetard > 0) Pastille('${l.enRetard}', Colors.red.shade800, icone: Icons.schedule),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
