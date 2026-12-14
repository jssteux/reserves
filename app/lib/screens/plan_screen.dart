import 'package:flutter/material.dart';

import '../donnees/depot.dart';
import '../models.dart';
import '../plan_view.dart';
import '../widgets.dart';
import 'reserve_detail_screen.dart';
import 'reserve_form_screen.dart';

/// Plan plein écran : réserves positionnées, création d'une réserve en touchant le plan.
class PlanScreen extends StatefulWidget {
  final Plan plan;
  final int? reserveMiseEnAvant;
  const PlanScreen({super.key, required this.plan, this.reserveMiseEnAvant});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  late Future<List<Reserve>> _future;
  bool _nonSoldees = false;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  void _charger() => setState(() {
    _future = depot.reserves(
      widget.plan.operationId,
      FiltresReserves()
        ..planId = widget.plan.id
        ..nonSoldees = _nonSoldees,
    );
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.plan.nom),
      actions: [
        PopupMenuButton<String>(
          onSelected: (_) => _supprimer(),
          itemBuilder: (_) => [const PopupMenuItem(value: 'suppr', child: Text('Supprimer le plan'))],
        ),
      ],
    ),
    body: Chargement<List<Reserve>>(
      future: _future,
      onRetry: _charger,
      builder: (context, reserves) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${reserves.length} réserve(s) · touchez le plan pour en créer une',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                FilterChip(
                  label: const Text('Non soldées'),
                  selected: _nonSoldees,
                  onSelected: (v) {
                    _nonSoldees = v;
                    _charger();
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ColoredBox(
              color: Colors.grey.shade200,
              child: PlanAvecEpingles(
                plan: widget.plan,
                reserves: reserves,
                reserveMiseEnAvant: widget.reserveMiseEnAvant,
                onTapPlan: _creerIci,
                onTapReserve: _apercu,
              ),
            ),
          ),
          const Padding(padding: EdgeInsets.all(8), child: LegendeStatuts()),
        ],
      ),
    ),
  );

  Future<void> _creerIci(Offset position) async {
    final cree = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ReserveFormScreen(
          operationId: widget.plan.operationId,
          planInitial: widget.plan,
          positionInitiale: position,
        ),
      ),
    );
    if (cree == true) _charger();
  }

  Future<void> _apercu(Reserve r) async {
    final ouvrir = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Réserve n°${r.numeroAffiche}', style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(r.description),
              const SizedBox(height: 8),
              Text(
                [
                  r.localisation.libelle,
                  r.lotLibelle,
                  r.entrepriseNom,
                ].where((s) => s != null && s.isNotEmpty).join(' · '),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  StatutPastille(r.statut),
                  Pastille(r.gravite.libelle, couleurGravite(r.gravite)),
                  if (r.enRetard) const RetardPastille(),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ouvrir la fiche')),
              ),
            ],
          ),
        ),
      ),
    );
    if (ouvrir != true || !mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => ReserveDetailScreen(reserveId: r.id)));
    _charger();
  }

  Future<void> _supprimer() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce plan ?'),
        content: const Text('Les réserves sont conservées mais perdent leur position sur le plan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await depot.supprimerPlan(widget.plan.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }
}
