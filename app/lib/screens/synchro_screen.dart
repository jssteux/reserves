import 'package:flutter/material.dart';

import '../donnees/depot.dart';
import '../donnees/depot_local.dart';
import '../donnees/synchro.dart';
import '../models.dart';
import '../widgets.dart';

Synchro? get synchroCourante => depot is DepotLocal ? (depot as DepotLocal).synchro : null;

/// Icône de la barre d'application : état de la synchronisation et nombre d'éléments à envoyer.
class IndicateurSynchro extends StatelessWidget {
  const IndicateurSynchro({super.key});

  @override
  Widget build(BuildContext context) {
    final s = synchroCourante;
    if (s == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final IconData icone;
        final String info;
        if (s.nbProblemes > 0) {
          icone = Icons.sync_problem;
          info = '${s.nbProblemes} à vérifier';
        } else if (s.enCours) {
          icone = Icons.sync;
          info = 'Synchronisation…';
        } else if (!s.joignable) {
          icone = Icons.cloud_off;
          info = 'Hors ligne';
        } else if (s.nbEnAttente > 0) {
          icone = Icons.cloud_upload_outlined;
          info = '${s.nbEnAttente} à synchroniser';
        } else {
          icone = Icons.cloud_done_outlined;
          info = 'À jour';
        }
        final compte = s.nbProblemes > 0 ? s.nbProblemes : s.nbEnAttente;
        return IconButton(
          tooltip: info,
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SynchroScreen())),
          icon: Badge(
            isLabelVisible: compte > 0,
            backgroundColor: s.nbProblemes > 0 ? Colors.red.shade700 : null,
            label: Text('$compte'),
            child: Icon(icone),
          ),
        );
      },
    );
  }
}

/// État de la synchronisation, éléments en attente et résolution des conflits.
class SynchroScreen extends StatefulWidget {
  const SynchroScreen({super.key});
  @override
  State<SynchroScreen> createState() => _SynchroScreenState();
}

class _SynchroScreenState extends State<SynchroScreen> {
  final Synchro s = synchroCourante!;
  late Future<List<ElementSynchro>> _future;

  @override
  void initState() {
    super.initState();
    _charger();
    s.addListener(_charger);
  }

  @override
  void dispose() {
    s.removeListener(_charger);
    super.dispose();
  }

  void _charger() {
    if (mounted) {
      setState(() {
        _future = s.elements();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Synchronisation')),
    body: ListenableBuilder(
      listenable: s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Card(
            child: ListTile(
              leading: Icon(s.joignable ? Icons.cloud_done_outlined : Icons.cloud_off, size: 36),
              title: Text(
                s.enCours
                    ? 'Synchronisation en cours…'
                    : s.joignable
                    ? (s.nbEnAttente == 0 && s.nbProblemes == 0
                          ? 'Tout est synchronisé'
                          : '${s.nbEnAttente} à synchroniser')
                    : 'Serveur injoignable : vos saisies sont conservées sur l\'appareil',
              ),
              subtitle: Text(
                [
                  if (s.derniere != null)
                    'Dernière synchronisation : ${formatJour(s.derniere)} '
                        '${s.derniere!.hour.toString().padLeft(2, '0')}:${s.derniere!.minute.toString().padLeft(2, '0')}',
                  if (s.derniereErreur != null) s.derniereErreur!,
                ].join('\n'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FilledButton.icon(
              onPressed: s.enCours ? null : () => s.synchroniser(),
              icon: const Icon(Icons.sync),
              label: const Text('Synchroniser maintenant'),
            ),
          ),
          FutureBuilder<List<ElementSynchro>>(
            future: _future,
            builder: (context, snap) {
              final elements = snap.data ?? const <ElementSynchro>[];
              if (elements.isEmpty) return const SizedBox.shrink();
              final problemes = elements.where((e) => e.etat != 'ATTENTE').toList();
              final attente = elements.where((e) => e.etat == 'ATTENTE').toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (problemes.isNotEmpty) _titre('À vérifier'),
                  for (final e in problemes) _probleme(e),
                  if (attente.isNotEmpty) _titre('En attente d\'envoi'),
                  for (final e in attente)
                    ListTile(
                      dense: true,
                      leading: Icon(e.type == 'PHOTO' ? Icons.photo_camera : Icons.schedule_send),
                      title: Text('${e.libelleType} · ${_reserve(e)}'),
                      subtitle: Text(
                        '${formatJour(e.date.toLocal())} '
                        '${e.date.toLocal().hour.toString().padLeft(2, '0')}:${e.date.toLocal().minute.toString().padLeft(2, '0')}',
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );

  String _reserve(ElementSynchro e) =>
      '${e.numero == null || e.numero == 0 ? 'nouvelle réserve' : 'n°${e.numero}'}'
      '${e.description == null ? '' : ' — ${e.description}'}';

  Widget _titre(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
    child: Text(t, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _probleme(ElementSynchro e) => Card(
    color: e.etat == 'CONFLIT' ? Colors.orange.shade50 : Colors.red.shade50,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Pastille(
                e.etat == 'CONFLIT' ? 'Conflit' : 'Refusé',
                e.etat == 'CONFLIT' ? Colors.orange.shade800 : Colors.red.shade700,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('${e.libelleType} · ${_reserve(e)}')),
            ],
          ),
          if (e.message != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(e.message!)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: () => s.garderVersionServeur(e.ordre),
                child: Text(e.etat == 'CONFLIT' ? 'Garder la version du serveur' : 'Abandonner ma saisie'),
              ),
              if (e.etat == 'CONFLIT')
                FilledButton(onPressed: () => s.garderMaVersion(e.ordre), child: const Text('Garder ma version')),
              if (e.etat != 'CONFLIT')
                FilledButton(onPressed: () => s.reessayer(e.ordre), child: const Text('Réessayer')),
            ],
          ),
        ],
      ),
    ),
  );
}
