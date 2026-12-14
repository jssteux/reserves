import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../donnees/depot.dart';
import '../images.dart';
import '../models.dart';
import '../widgets.dart';
import 'plan_screen.dart';

/// Plans de l'opération (un par bâtiment / niveau).
class PlansTab extends StatefulWidget {
  final int operationId;
  const PlansTab({super.key, required this.operationId});
  @override
  State<PlansTab> createState() => _PlansTabState();
}

class _PlansTabState extends State<PlansTab> {
  late Future<List<Plan>> _future;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = depot.plans(widget.operationId);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _importer,
      icon: const Icon(Icons.upload_file),
      label: const Text('Importer un plan'),
    ),
    body: Chargement<List<Plan>>(
      future: _future,
      onRetry: _charger,
      builder: (context, plans) => plans.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Aucun plan.\nImportez une image (PNG ou JPEG) par niveau pour y placer les réserves.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : GridView.extent(
              maxCrossAxisExtent: 420,
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
              childAspectRatio: 1.25,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [for (final p in plans) _carte(p)],
            ),
    ),
  );

  Widget _carte(Plan p) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => PlanScreen(plan: p)));
        _charger();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ColoredBox(
              color: Colors.grey.shade100,
              child: Image(image: imagePlan(p), fit: BoxFit.contain),
            ),
          ),
          ListTile(
            title: Text(p.nom),
            subtitle: Text(
              p.sousTitre.isEmpty ? '${p.nbReserves} réserve(s)' : '${p.sousTitre} · ${p.nbReserves} réserve(s)',
            ),
            trailing: p.nbNonSoldees > 0
                ? Pastille('${p.nbNonSoldees}', Colors.orange.shade800, icone: Icons.flag)
                : null,
          ),
        ],
      ),
    ),
  );

  Future<void> _importer() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (x == null || !mounted) return;
    final nom = TextEditingController(), batiment = TextEditingController(), niveau = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nom,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nom *', hintText: 'ex. Bât. A R+1'),
            ),
            TextField(
              controller: batiment,
              decoration: const InputDecoration(labelText: 'Bâtiment'),
            ),
            TextField(
              controller: niveau,
              decoration: const InputDecoration(labelText: 'Niveau'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Importer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await depot.importerPlan(
        widget.operationId,
        await x.readAsBytes(),
        x.name,
        nom: nom.text.trim().isEmpty ? x.name : nom.text.trim(),
        batiment: batiment.text.trim(),
        niveau: niveau.text.trim(),
      );
      _charger();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }
}
