import 'package:flutter/material.dart';

import 'models.dart';

Color couleurStatut(Statut s) => switch (s) {
      Statut.OUVERTE => Colors.red.shade600,
      Statut.EN_COURS => Colors.orange.shade700,
      Statut.LEVEE => Colors.blue.shade600,
      Statut.VALIDEE => Colors.green.shade600,
      Statut.REFUSEE => Colors.purple.shade400,
    };

Color couleurGravite(Gravite g) => switch (g) {
      Gravite.MINEURE => Colors.blueGrey,
      Gravite.MAJEURE => Colors.orange.shade800,
      Gravite.BLOQUANTE => Colors.red.shade800,
    };

class Pastille extends StatelessWidget {
  final String texte;
  final Color couleur;
  final IconData? icone;
  const Pastille(this.texte, this.couleur, {super.key, this.icone});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: couleur.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: couleur.withValues(alpha: 0.5)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icone != null) ...[Icon(icone, size: 12, color: couleur), const SizedBox(width: 4)],
          Text(texte, style: TextStyle(color: couleur, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

class StatutPastille extends StatelessWidget {
  final Statut statut;
  const StatutPastille(this.statut, {super.key});
  @override
  Widget build(BuildContext context) => Pastille(statut.libelle, couleurStatut(statut));
}

class RetardPastille extends StatelessWidget {
  const RetardPastille({super.key});
  @override
  Widget build(BuildContext context) => Pastille('En retard', Colors.red.shade800, icone: Icons.schedule);
}

/// Petit compteur coloré utilisé sur les cartes et le tableau de bord.
class Compteur extends StatelessWidget {
  final String libelle;
  final int valeur;
  final Color couleur;
  const Compteur(this.libelle, this.valeur, this.couleur, {super.key});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$valeur', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: couleur)),
        Text(libelle, style: Theme.of(context).textTheme.bodySmall),
      ]);
}

/// Affiche un Future avec chargement, erreur et bouton "Réessayer".
class Chargement<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(BuildContext, T) builder;
  final VoidCallback onRetry;
  const Chargement({super.key, required this.future, required this.builder, required this.onRetry});

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off, size: 48),
                  const SizedBox(height: 8),
                  Text('Impossible de joindre l\'API\n${snap.error}', textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
                ]),
              ),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          return builder(context, snap.data as T);
        },
      );
}

void afficherErreur(BuildContext context, Object e) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red.shade700));
}
