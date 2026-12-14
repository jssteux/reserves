import '../models.dart';

/// Règles de transition, identiques à celles de l'API (pour travailler hors ligne).
Statut? statutCible(Statut depuis, ActionReserve action) => switch (action) {
  ActionReserve.DEMARRER => (depuis == Statut.OUVERTE || depuis == Statut.REFUSEE) ? Statut.EN_COURS : null,
  ActionReserve.LEVER =>
    (depuis == Statut.OUVERTE || depuis == Statut.EN_COURS || depuis == Statut.REFUSEE) ? Statut.LEVEE : null,
  ActionReserve.VALIDER => depuis == Statut.LEVEE ? Statut.VALIDEE : null,
  ActionReserve.REFUSER => depuis == Statut.LEVEE ? Statut.REFUSEE : null,
  ActionReserve.ROUVRIR => depuis == Statut.VALIDEE ? Statut.OUVERTE : null,
};

List<ActionReserve> actionsPossibles(Statut s) => ActionReserve.values.where((a) => statutCible(s, a) != null).toList();

bool estEnRetard(Map<String, dynamic> reserve) {
  final echeance = reserve['echeance'] as String?;
  if (echeance == null || reserve['statut'] == Statut.VALIDEE.name) return false;
  final now = DateTime.now();
  return DateTime.parse(echeance).isBefore(DateTime(now.year, now.month, now.day));
}
