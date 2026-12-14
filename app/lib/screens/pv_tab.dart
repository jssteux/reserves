import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../donnees/depot.dart';
import '../models.dart';
import '../widgets.dart';

/// Procès-verbaux de réception de l'opération.
class PvTab extends StatefulWidget {
  final int operationId;
  const PvTab({super.key, required this.operationId});
  @override
  State<PvTab> createState() => _PvTabState();
}

class _PvTabState extends State<PvTab> {
  late Future<List<Pv>> _future;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = depot.pvs(widget.operationId);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _etablir,
      icon: const Icon(Icons.note_add),
      label: const Text('Établir un PV'),
    ),
    body: Chargement<List<Pv>>(
      future: _future,
      onRetry: _charger,
      builder: (context, pvs) => pvs.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucun PV de réception.\nUn PV reprend toutes les réserves non soldées des phases OPR et réception.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 88, top: 6),
              children: [
                for (final pv in pvs)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.picture_as_pdf, size: 36),
                      title: Text('PV du ${formatJour(pv.dateReception)}'),
                      subtitle: Text(
                        [
                          pv.lotLibelle ?? 'Tous lots',
                          pv.avecReserves ? 'avec ${pv.nbReserves} réserve(s)' : 'sans réserve',
                          if (pv.delaiLeveeJours != null) 'levée sous ${pv.delaiLeveeJours} j',
                          if (pv.avecReserves && pv.avecPhotos) 'avec annexe photos',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: () =>
                          launchUrl(Uri.parse(Api.instance.url(pv.pdfUrl)), mode: LaunchMode.externalApplication),
                    ),
                  ),
              ],
            ),
    ),
  );

  Future<void> _etablir() async {
    final lots = await depot.lots(widget.operationId);
    if (!mounted) return;
    DateTime date = DateTime.now();
    int? lotId;
    final delai = TextEditingController(text: '60');
    var avecPhotos = true;
    final obs = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('PV de réception'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('Date de réception'),
                  subtitle: Text(formatJour(date)),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2040),
                      initialDate: date,
                    );
                    if (d != null) setD(() => date = d);
                  },
                ),
                DropdownButtonFormField<int?>(
                  value: lotId,
                  decoration: const InputDecoration(labelText: 'Lot'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tous lots')),
                    for (final l in lots) DropdownMenuItem(value: l.id, child: Text(l.libelle)),
                  ],
                  onChanged: (v) => setD(() => lotId = v),
                ),
                TextField(
                  controller: delai,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Délai de levée (jours)'),
                ),
                TextField(
                  controller: obs,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Observations'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Inclure les photos'),
                  subtitle: const Text('Annexe avec les photos et la position sur plan de chaque réserve'),
                  value: avecPhotos,
                  onChanged: (v) => setD(() => avecPhotos = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Établir')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await depot.creerPv(
        widget.operationId,
        date,
        lotId,
        obs.text.trim(),
        int.tryParse(delai.text),
        avecPhotos: avecPhotos,
      );
      _charger();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }
}
