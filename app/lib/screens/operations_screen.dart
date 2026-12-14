import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../widgets.dart';
import 'operation_screen.dart';

class OperationsScreen extends StatefulWidget {
  const OperationsScreen({super.key});
  @override
  State<OperationsScreen> createState() => _OperationsScreenState();
}

class _OperationsScreenState extends State<OperationsScreen> {
  late Future<List<Operation>> _future;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = Api.instance.operations();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Mes opérations')),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _nouvelleOperation,
      icon: const Icon(Icons.add),
      label: const Text('Opération'),
    ),
    body: RefreshIndicator(
      onRefresh: () async => _charger(),
      child: Chargement<List<Operation>>(
        future: _future,
        onRetry: _charger,
        builder: (context, ops) => ops.isEmpty
            ? const Center(child: Text('Aucune opération'))
            : ListView(
                padding: const EdgeInsets.only(bottom: 88, top: 6),
                children: [for (final op in ops) _carte(op)],
              ),
      ),
    ),
  );

  Widget _carte(Operation op) {
    final c = op.compteurs;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => OperationScreen(operation: op)));
          _charger();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(op.nom, style: Theme.of(context).textTheme.titleMedium),
              if (op.maitreOuvrage != null) Text(op.maitreOuvrage!, style: Theme.of(context).textTheme.bodySmall),
              if (op.adresse != null) Text(op.adresse!, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 8),
              Text(
                op.dateReception == null
                    ? 'Réception non prononcée'
                    : 'Réception ${formatJour(op.dateReception)} · fin GPA ${formatJour(op.finGpa)}',
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: c.avancement, minHeight: 6),
              ),
              const SizedBox(height: 4),
              Text(
                '${c.validees} / ${c.total} réserves levées et validées',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Compteur('Non soldées', c.nonSoldees, Colors.orange.shade800),
                  Compteur('En retard', c.enRetard, Colors.red.shade700),
                  Compteur('À valider', c.aValider, Colors.blue.shade700),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _nouvelleOperation() async {
    final nom = TextEditingController(), adresse = TextEditingController(), mo = TextEditingController();
    DateTime? reception;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Nouvelle opération'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nom,
                  decoration: const InputDecoration(labelText: 'Nom *'),
                ),
                TextField(
                  controller: mo,
                  decoration: const InputDecoration(labelText: 'Maître d\'ouvrage'),
                ),
                TextField(
                  controller: adresse,
                  decoration: const InputDecoration(labelText: 'Adresse'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.event),
                  label: Text(reception == null ? 'Date de réception (optionnelle)' : formatJour(reception)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2040),
                      initialDate: DateTime.now(),
                    );
                    if (d != null) setD(() => reception = d);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Créer')),
          ],
        ),
      ),
    );
    if (ok != true || nom.text.trim().isEmpty) return;
    try {
      await Api.instance.creerOperation(nom.text.trim(), adresse.text.trim(), mo.text.trim(), reception);
      _charger();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }
}
