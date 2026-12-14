import 'package:flutter/material.dart';

import '../donnees/depot.dart';
import '../models.dart';
import '../widgets.dart';
import 'reserve_detail_screen.dart';

class ReservesTab extends StatefulWidget {
  final int operationId;
  final FiltresReserves filtres;
  final VoidCallback onChange;
  const ReservesTab({super.key, required this.operationId, required this.filtres, required this.onChange});
  @override
  State<ReservesTab> createState() => _ReservesTabState();
}

class _ReservesTabState extends State<ReservesTab> {
  late Future<List<Reserve>> _future;
  List<Lot> _lots = [];
  List<Entreprise> _entreprises = [];
  late final _recherche = TextEditingController(text: widget.filtres.q);

  FiltresReserves get f => widget.filtres;

  @override
  void initState() {
    super.initState();
    _charger();
    depot.lots(widget.operationId).then((l) => mounted ? setState(() => _lots = l) : null);
    depot.entreprises().then((e) => mounted ? setState(() => _entreprises = e) : null);
  }

  void _charger() => setState(() {
    _future = depot.reserves(widget.operationId, f);
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: TextField(
          controller: _recherche,
          decoration: InputDecoration(
            hintText: 'Rechercher (description, logement…)',
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              icon: Badge(isLabelVisible: f.actifs, child: const Icon(Icons.tune)),
              tooltip: 'Filtres',
              onPressed: _ouvrirFiltres,
            ),
          ),
          onSubmitted: (v) {
            f.q = v.trim();
            _charger();
          },
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            _chip('Non soldées', f.nonSoldees, (v) => f.nonSoldees = v),
            _chip('En retard', f.enRetard, (v) => f.enRetard = v),
            _chip(
              'À valider',
              f.statuts.length == 1 && f.statuts.contains(Statut.LEVEE),
              (v) => f.statuts = v ? {Statut.LEVEE} : {},
            ),
            if (f.lotId != null)
              _supprimable(
                'Lot : ${_lots.where((l) => l.id == f.lotId).firstOrNull?.libelle ?? '…'}',
                () => f.lotId = null,
              ),
            if (f.entrepriseId != null)
              _supprimable(
                _entreprises.where((e) => e.id == f.entrepriseId).firstOrNull?.raisonSociale ?? 'Entreprise',
                () => f.entrepriseId = null,
              ),
            if (f.phase != null) _supprimable('Phase : ${f.phase!.libelle}', () => f.phase = null),
          ],
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () async => _charger(),
          child: Chargement<List<Reserve>>(
            future: _future,
            onRetry: _charger,
            builder: (context, reserves) => reserves.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 80),
                      Center(child: Text('Aucune réserve pour ces critères')),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: reserves.length + 1,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) => i == 0
                        ? Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: Text(
                              '${reserves.length} réserve(s)',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          )
                        : _ligne(reserves[i - 1]),
                  ),
          ),
        ),
      ),
    ],
  );

  Widget _chip(String label, bool selected, void Function(bool) set) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (v) {
        set(v);
        _charger();
      },
    ),
  );

  Widget _supprimable(String label, VoidCallback clear) => Padding(
    padding: const EdgeInsets.only(right: 6),
    child: InputChip(
      label: Text(label),
      selected: true,
      onDeleted: () {
        clear();
        _charger();
      },
    ),
  );

  Widget _ligne(Reserve r) => ListTile(
    leading: CircleAvatar(
      backgroundColor: couleurStatut(r.statut).withValues(alpha: 0.15),
      child: Text(
        r.numeroAffiche,
        style: TextStyle(color: couleurStatut(r.statut), fontWeight: FontWeight.bold),
      ),
    ),
    title: Text(r.description, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [r.localisation.libelle, r.lotLibelle, r.entrepriseNom].where((s) => s != null && s.isNotEmpty).join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            StatutPastille(r.statut),
            Pastille(r.gravite.libelle, couleurGravite(r.gravite)),
            Pastille(r.phase.libelle, Colors.blueGrey),
            if (r.enRetard) const RetardPastille(),
            if (r.enAttente) Pastille('À synchroniser', Colors.blueGrey, icone: Icons.cloud_upload_outlined),
          ],
        ),
      ],
    ),
    trailing: r.echeance == null
        ? null
        : Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.event, size: 16),
              Text(formatJour(r.echeance), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
    isThreeLine: true,
    onTap: () async {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => ReserveDetailScreen(reserveId: r.id)));
      _charger();
    },
  );

  Future<void> _ouvrirFiltres() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Filtres', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: f.lotId,
                  decoration: const InputDecoration(labelText: 'Lot'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Tous les lots')),
                    for (final l in _lots) DropdownMenuItem(value: l.id, child: Text(l.libelle)),
                  ],
                  onChanged: (v) => setS(() => f.lotId = v),
                ),
                DropdownButtonFormField<int?>(
                  value: f.entrepriseId,
                  decoration: const InputDecoration(labelText: 'Entreprise'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Toutes les entreprises')),
                    for (final e in _entreprises) DropdownMenuItem(value: e.id, child: Text(e.raisonSociale)),
                  ],
                  onChanged: (v) => setS(() => f.entrepriseId = v),
                ),
                DropdownButtonFormField<Phase?>(
                  value: f.phase,
                  decoration: const InputDecoration(labelText: 'Phase'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Toutes les phases')),
                    for (final p in Phase.values) DropdownMenuItem(value: p, child: Text(p.libelle)),
                  ],
                  onChanged: (v) => setS(() => f.phase = v),
                ),
                const SizedBox(height: 12),
                const Text('Statut'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in Statut.values)
                      FilterChip(
                        label: Text(s.libelle),
                        selected: f.statuts.contains(s),
                        onSelected: (v) => setS(() => v ? f.statuts.add(s) : f.statuts.remove(s)),
                      ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Seulement en retard'),
                  value: f.enRetard,
                  onChanged: (v) => setS(() => f.enRetard = v),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => setS(() {
                        f
                          ..lotId = null
                          ..entrepriseId = null
                          ..phase = null
                          ..statuts = {}
                          ..enRetard = false
                          ..nonSoldees = false;
                      }),
                      child: const Text('Réinitialiser'),
                    ),
                    FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Appliquer')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    _charger();
  }
}
