import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../models.dart';
import '../widgets.dart';

/// Saisie ou modification d'une réserve, pensée pour le terrain (photo en un geste).
class ReserveFormScreen extends StatefulWidget {
  final int operationId;
  final Reserve? reserve;
  const ReserveFormScreen({super.key, required this.operationId, this.reserve});
  @override
  State<ReserveFormScreen> createState() => _ReserveFormScreenState();
}

class _ReserveFormScreenState extends State<ReserveFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _description = TextEditingController(text: widget.reserve?.description);
  late final _batiment = TextEditingController(text: widget.reserve?.localisation.batiment);
  late final _niveau = TextEditingController(text: widget.reserve?.localisation.niveau);
  late final _local = TextEditingController(text: widget.reserve?.localisation.local);
  late final _piece = TextEditingController(text: widget.reserve?.localisation.piece);
  late int? _lotId = widget.reserve?.lotId;
  late int? _entrepriseId = widget.reserve?.entrepriseId;
  late Gravite _gravite = widget.reserve?.gravite ?? Gravite.MINEURE;
  late Phase _phase = widget.reserve?.phase ?? Phase.RECEPTION;
  late DateTime? _echeance = widget.reserve?.echeance ?? DateTime.now().add(const Duration(days: 30));
  final List<(Uint8List, String)> _photos = [];
  List<Lot> _lots = [];
  List<Entreprise> _entreprises = [];
  bool _envoi = false;

  bool get _edition => widget.reserve != null;

  @override
  void initState() {
    super.initState();
    Api.instance.lots(widget.operationId).then((l) => mounted ? setState(() => _lots = l) : null);
    Api.instance.entreprises().then((e) => mounted ? setState(() => _entreprises = e) : null);
  }

  Future<void> _prendrePhoto(ImageSource source) async {
    final picker = ImagePicker();
    final images = source == ImageSource.camera
        ? [if (await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 80) case final x?) x]
        : await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
    for (final x in images) {
      final octets = await x.readAsBytes();
      setState(() => _photos.add((octets, x.name)));
    }
  }

  Future<void> _enregistrer() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _envoi = true);
    final input = ReserveInput(
      description: _description.text.trim(),
      lotId: _lotId!,
      entrepriseId: _entrepriseId,
      localisation: Localisation(
        batiment: _batiment.text.trim(),
        niveau: _niveau.text.trim(),
        local: _local.text.trim(),
        piece: _piece.text.trim(),
      ),
      gravite: _gravite,
      phase: _phase,
      echeance: _echeance,
    );
    try {
      final r = _edition
          ? await Api.instance.modifierReserve(widget.reserve!.id, input)
          : await Api.instance.creerReserve(widget.operationId, input);
      for (final (octets, nom) in _photos) {
        await Api.instance.ajouterPhoto(r.reserve.id, octets, nom);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _envoi = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lot = _lots.where((l) => l.id == _lotId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(_edition ? 'Réserve n°${widget.reserve!.numero}' : 'Nouvelle réserve')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Photos en premier : sur le terrain on photographie d'abord.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, (octets, _)) in _photos.indexed)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.memory(octets, width: 96, height: 96, fit: BoxFit.cover),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: () => setState(() => _photos.removeAt(i)),
                        ),
                      ),
                    ],
                  ),
                _boutonPhoto(Icons.photo_camera, 'Photo', () => _prendrePhoto(ImageSource.camera)),
                _boutonPhoto(Icons.photo_library, 'Galerie', () => _prendrePhoto(ImageSource.gallery)),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _description,
              decoration: const InputDecoration(labelText: 'Description du désordre *', border: OutlineInputBorder()),
              maxLines: 3,
              validator: (v) => v == null || v.trim().isEmpty ? 'Obligatoire' : null,
            ),
            const SizedBox(height: 16),
            Text('Localisation', style: Theme.of(context).textTheme.titleSmall),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _batiment,
                    decoration: const InputDecoration(labelText: 'Bâtiment'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _niveau,
                    decoration: const InputDecoration(labelText: 'Niveau'),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _local,
                    decoration: const InputDecoration(labelText: 'Logement / local'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _piece,
                    decoration: const InputDecoration(labelText: 'Pièce'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              value: _lots.any((l) => l.id == _lotId) ? _lotId : null,
              decoration: const InputDecoration(labelText: 'Lot *'),
              items: [for (final l in _lots) DropdownMenuItem(value: l.id, child: Text(l.libelle))],
              onChanged: (v) => setState(() {
                _lotId = v;
                _entrepriseId = null;
              }),
              validator: (v) => v == null ? 'Choisir un lot' : null,
            ),
            DropdownButtonFormField<int?>(
              value: _entreprises.any((e) => e.id == _entrepriseId) ? _entrepriseId : null,
              decoration: InputDecoration(
                labelText: 'Entreprise responsable',
                helperText: _entrepriseId == null && lot?.entrepriseNom != null
                    ? 'Par défaut : ${lot!.entrepriseNom}'
                    : null,
              ),
              items: [
                const DropdownMenuItem(value: null, child: Text('Titulaire du lot')),
                for (final e in _entreprises) DropdownMenuItem(value: e.id, child: Text(e.raisonSociale)),
              ],
              onChanged: (v) => setState(() => _entrepriseId = v),
            ),
            const SizedBox(height: 16),
            Text('Gravité', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            SegmentedButton<Gravite>(
              segments: [for (final g in Gravite.values) ButtonSegment(value: g, label: Text(g.libelle))],
              selected: {_gravite},
              onSelectionChanged: (s) => setState(() => _gravite = s.first),
            ),
            const SizedBox(height: 16),
            Text('Phase', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            SegmentedButton<Phase>(
              segments: [for (final p in Phase.values) ButtonSegment(value: p, label: Text(p.libelle))],
              selected: {_phase},
              onSelectionChanged: (s) => setState(() => _phase = s.first),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Échéance de levée'),
              subtitle: Text(formatJour(_echeance)),
              trailing: Wrap(
                children: [
                  for (final j in [8, 15, 30])
                    TextButton(
                      onPressed: () => setState(() => _echeance = DateTime.now().add(Duration(days: j))),
                      child: Text('+$j j'),
                    ),
                ],
              ),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  firstDate: DateTime(2015),
                  lastDate: DateTime(2040),
                  initialDate: _echeance ?? DateTime.now(),
                );
                if (d != null) setState(() => _echeance = d);
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _envoi ? null : _enregistrer,
            icon: _envoi
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save),
            label: Text(_edition ? 'Enregistrer' : 'Créer la réserve'),
          ),
        ),
      ),
    );
  }

  Widget _boutonPhoto(IconData icone, String label, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icone), Text(label)]),
    ),
  );
}
