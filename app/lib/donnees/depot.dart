import 'dart:typed_data';

import '../models.dart';

/// Accès aux données utilisé par les écrans.
/// En ligne (Web) : l'API directement. Sur mobile : la base locale, synchronisée avec l'API.
abstract class Depot {
  bool get horsLigne;

  Future<List<Operation>> operations();
  Future<Operation> creerOperation(String nom, String? adresse, String? maitreOuvrage, DateTime? reception);
  Future<TableauDeBord> tableauDeBord(int operationId);
  Future<List<Lot>> lots(int operationId);
  Future<List<Entreprise>> entreprises();
  Future<List<Reserve>> reserves(int operationId, FiltresReserves f);
  Future<ReserveDetail> reserve(int id);
  Future<ReserveDetail> creerReserve(int operationId, ReserveInput in_);
  Future<ReserveDetail> modifierReserve(int id, ReserveInput in_);
  Future<void> supprimerReserve(int id);
  Future<ReserveDetail> transition(int id, ActionReserve action, String? commentaire);
  Future<void> ajouterPhoto(int reserveId, Uint8List octets, String nom, {bool preuveLevee = false});
  Future<List<Plan>> plans(int operationId);
  Future<Plan> importerPlan(
    int operationId,
    Uint8List octets,
    String nomFichier, {
    required String nom,
    String? batiment,
    String? niveau,
  });
  Future<void> supprimerPlan(int id);
  Future<List<Pv>> pvs(int operationId);
  Future<Pv> creerPv(
    int operationId,
    DateTime date,
    int? lotId,
    String? observations,
    int? delai, {
    bool avecPhotos = true,
  });
}

/// Dépôt utilisé par l'application, choisi au démarrage (voir main.dart).
late Depot depot;
