import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../donnees/depot.dart';
import '../images.dart';
import '../models.dart';
import '../plan_view.dart';
import '../widgets.dart';
import 'plan_screen.dart';
import 'reserve_form_screen.dart';

class ReserveDetailScreen extends StatefulWidget {
  final int reserveId;
  const ReserveDetailScreen({super.key, required this.reserveId});
  @override
  State<ReserveDetailScreen> createState() => _ReserveDetailScreenState();
}

class _ReserveDetailScreenState extends State<ReserveDetailScreen> {
  late Future<ReserveDetail> _future;
  Plan? _plan;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = depot.reserve(widget.reserveId).then((d) async {
      final r = d.reserve;
      final plan = r.estPlacee ? (await depot.plans(r.operationId)).where((p) => p.id == r.planId).firstOrNull : null;
      if (mounted) setState(() => _plan = plan);
      return d;
    });
  });

  @override
  Widget build(BuildContext context) => Chargement<ReserveDetail>(
    future: _future,
    onRetry: _charger,
    builder: (context, d) {
      final r = d.reserve;
      return Scaffold(
        appBar: AppBar(
          title: Text('Réserve n°${r.numeroAffiche}'),
          actions: [
            IconButton(icon: const Icon(Icons.edit), tooltip: 'Modifier', onPressed: () => _modifier(r)),
            PopupMenuButton<String>(
              onSelected: (_) => _supprimer(r),
              itemBuilder: (_) => [const PopupMenuItem(value: 'suppr', child: Text('Supprimer'))],
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async => _charger(),
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          StatutPastille(r.statut),
                          Pastille(r.gravite.libelle, couleurGravite(r.gravite)),
                          Pastille(r.phase.libelle, Colors.blueGrey),
                          if (r.enRetard) const RetardPastille(),
                          if (r.enAttente)
                            Pastille('À synchroniser', Colors.blueGrey, icone: Icons.cloud_upload_outlined),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(r.description, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 12),
                      _info(Icons.place, r.localisation.libelle.isEmpty ? '-' : r.localisation.libelle),
                      _info(Icons.construction, r.lotLibelle),
                      _info(Icons.business, r.entrepriseNom ?? 'Aucune entreprise'),
                      _info(Icons.event, 'Échéance : ${formatJour(r.echeance)}'),
                      if (r.dateLevee != null)
                        _info(Icons.build_circle, 'Levée déclarée le ${formatJour(r.dateLevee)}'),
                      if (r.dateValidation != null) _info(Icons.verified, 'Validée le ${formatJour(r.dateValidation)}'),
                    ],
                  ),
                ),
              ),
              if (r.actionsPossibles.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in r.actionsPossibles)
                        a == ActionReserve.VALIDER
                            ? FilledButton.icon(
                                onPressed: () => _transition(r, a),
                                icon: const Icon(Icons.check),
                                label: Text(a.libelle),
                              )
                            : OutlinedButton(onPressed: () => _transition(r, a), child: Text(a.libelle)),
                    ],
                  ),
                ),
              if (_plan != null && r.estPlacee) ...[
                _titre('Plan : ${_plan!.nom}'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PlanScreen(plan: _plan!, reserveMiseEnAvant: r.id),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ColoredBox(
                        color: Colors.grey.shade100,
                        child: PlanAvecEpingles(plan: _plan!, reserves: [r], reserveMiseEnAvant: r.id, zoomable: false),
                      ),
                    ),
                  ),
                ),
              ],
              _titre(
                'Photos (${d.photos.length})',
                action: IconButton(icon: const Icon(Icons.add_a_photo), onPressed: () => _ajouterPhoto(r)),
              ),
              if (d.photos.isEmpty)
                const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Aucune photo'))
              else
                SizedBox(
                  height: 120,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      for (final p in d.photos)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => _agrandir(p),
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: PhotoImage(p, vignette: true, width: 120, height: 120, fit: BoxFit.cover),
                                ),
                                if (p.enAttenteEnvoi)
                                  const Positioned(
                                    right: 4,
                                    top: 4,
                                    child: Icon(Icons.cloud_upload, size: 18, color: Colors.white),
                                  ),
                                if (p.preuveLevee)
                                  const Positioned(
                                    left: 4,
                                    bottom: 4,
                                    child: Pastille('Levée', Colors.green, icone: Icons.check),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              _titre('Historique'),
              for (final h in d.historique.reversed)
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.circle,
                    size: 12,
                    color: h.statutApres == null ? null : couleurStatut(h.statutApres!),
                  ),
                  title: Text(
                    h.statutAvant == null ? 'Création' : '${h.statutAvant!.libelle} → ${h.statutApres!.libelle}',
                  ),
                  subtitle: Text(
                    [
                      '${formatJour(h.date.toLocal())} ${h.date.toLocal().hour.toString().padLeft(2, '0')}:${h.date.toLocal().minute.toString().padLeft(2, '0')}',
                      if (h.auteur != null) h.auteur!,
                      if (h.commentaire != null && h.commentaire!.isNotEmpty) h.commentaire!,
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _info(IconData icone, String texte) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(icone, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(texte)),
      ],
    ),
  );

  Widget _titre(String texte, {Widget? action}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 4, 4),
    child: Row(
      children: [
        Expanded(child: Text(texte, style: Theme.of(context).textTheme.titleMedium)),
        if (action != null) action,
      ],
    ),
  );

  Future<void> _transition(Reserve r, ActionReserve a) async {
    String? commentaire;
    if (a == ActionReserve.REFUSER || a == ActionReserve.LEVER || a == ActionReserve.ROUVRIR) {
      final ctrl = TextEditingController();
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(a.libelle),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            maxLines: 3,
            decoration: InputDecoration(labelText: a == ActionReserve.REFUSER ? 'Motif du refus *' : 'Commentaire'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmer')),
          ],
        ),
      );
      if (ok != true) return;
      commentaire = ctrl.text.trim();
    }
    try {
      await depot.transition(r.id, a, commentaire);
      _charger();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }

  Future<void> _ajouterPhoto(Reserve r) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final x = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (x == null) return;
    try {
      // Une photo ajoutée après déclaration de levée sert de preuve.
      await depot.ajouterPhoto(
        r.id,
        await x.readAsBytes(),
        x.name,
        preuveLevee: r.statut == Statut.LEVEE || r.statut == Statut.VALIDEE,
      );
      _charger();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }

  void _agrandir(Photo p) => showDialog(
    context: context,
    builder: (ctx) => Dialog(child: InteractiveViewer(child: PhotoImage(p))),
  );

  Future<void> _modifier(Reserve r) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReserveFormScreen(operationId: r.operationId, reserve: r),
      ),
    );
    if (ok == true) _charger();
  }

  Future<void> _supprimer(Reserve r) async {
    if (r.datePv != null) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Suppression impossible'),
          content: Text(
            'Cette réserve figure dans le PV de réception du ${formatJour(r.datePv)} : '
            'elle ne peut pas être supprimée. Pour la solder, levez-la puis validez-la.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer la réserve ?'),
        content: const Text('Cette action est définitive.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await depot.supprimerReserve(widget.reserveId);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }
}
