import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'config.dart';
import 'donnees/depot.dart';
import 'models.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);
  @override
  String toString() => message;
}

/// Client REST de l'API Java.
class Api implements Depot {
  Api._();
  static final instance = Api._();

  @override
  bool get horsLigne => false;

  final _client = http.Client();
  static const _delai = Duration(seconds: 30);

  /// Adresse de l'API (modifiable pour les tests).
  String base = apiUrl;

  /// Client indépendant (tests).
  Api.vers(this.base);

  String url(String path) => '$base$path';

  Uri _uri(String path, [Map<String, dynamic>? query]) =>
      Uri.parse(url(path)).replace(queryParameters: query == null || query.isEmpty ? null : query);

  static const _json = {'Content-Type': 'application/json', 'X-Utilisateur': utilisateurCourant};

  dynamic _decode(http.Response r) {
    if (r.statusCode >= 400) {
      String msg = 'Erreur ${r.statusCode}';
      try {
        msg = (jsonDecode(utf8.decode(r.bodyBytes)) as Map)['detail'] ?? msg;
      } catch (_) {}
      throw ApiException(r.statusCode, msg);
    }
    if (r.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Future<dynamic> _get(String path, [Map<String, dynamic>? q]) async =>
      _decode(await _client.get(_uri(path, q)).timeout(_delai));
  Future<dynamic> _post(String path, Object body) async =>
      _decode(await _client.post(_uri(path), headers: _json, body: jsonEncode(body)).timeout(_delai));
  Future<dynamic> _put(String path, Object body) async =>
      _decode(await _client.put(_uri(path), headers: _json, body: jsonEncode(body)));

  @override
  Future<List<Operation>> operations() async =>
      (await _get('/api/operations') as List).map((o) => Operation.fromJson(o)).toList();

  @override
  Future<Operation> creerOperation(String nom, String? adresse, String? maitreOuvrage, DateTime? reception) async =>
      Operation.fromJson(
        await _post('/api/operations', {
          'nom': nom,
          'adresse': adresse,
          'maitreOuvrage': maitreOuvrage,
          'dateReception': reception == null ? null : jourIso(reception),
        }),
      );

  @override
  Future<TableauDeBord> tableauDeBord(int operationId) async =>
      TableauDeBord.fromJson(await _get('/api/operations/$operationId/tableau-de-bord'));

  @override
  Future<List<Lot>> lots(int operationId) async =>
      (await _get('/api/operations/$operationId/lots') as List).map((l) => Lot.fromJson(l)).toList();

  @override
  Future<List<Entreprise>> entreprises() async =>
      (await _get('/api/entreprises') as List).map((e) => Entreprise.fromJson(e)).toList();

  @override
  Future<List<Reserve>> reserves(int operationId, FiltresReserves f) async =>
      (await _get('/api/operations/$operationId/reserves', f.toQuery()) as List)
          .map((r) => Reserve.fromJson(r))
          .toList();

  @override
  Future<ReserveDetail> reserve(int id) async => ReserveDetail.fromJson(await _get('/api/reserves/$id'));

  @override
  Future<ReserveDetail> creerReserve(int operationId, ReserveInput in_) async =>
      ReserveDetail.fromJson(await _post('/api/operations/$operationId/reserves', in_.toJson()));

  @override
  Future<ReserveDetail> modifierReserve(int id, ReserveInput in_) async =>
      ReserveDetail.fromJson(await _put('/api/reserves/$id', in_.toJson()));

  @override
  Future<void> supprimerReserve(int id) async => _decode(await _client.delete(_uri('/api/reserves/$id')));

  @override
  Future<ReserveDetail> transition(int id, ActionReserve action, String? commentaire) async => ReserveDetail.fromJson(
    await _post('/api/reserves/$id/transitions', {
      'action': action.name,
      'auteur': utilisateurCourant,
      'commentaire': commentaire,
    }),
  );

  @override
  Future<void> ajouterPhoto(int reserveId, Uint8List octets, String nom, {bool preuveLevee = false}) async =>
      envoyerPhoto(reserveId, octets, nom, preuveLevee: preuveLevee);

  /// Envoi d'une photo ; avec [uuid], un renvoi ne crée pas de doublon. Renvoie la photo créée (JSON).
  Future<Map<String, dynamic>> envoyerPhoto(
    int reserveId,
    Uint8List octets,
    String nom, {
    bool preuveLevee = false,
    String? uuid,
  }) async {
    final req = http.MultipartRequest('POST', _uri('/api/reserves/$reserveId/photos'))
      ..fields['preuveLevee'] = '$preuveLevee'
      ..fields.addAll({if (uuid != null) 'uuid': uuid})
      ..files.add(
        http.MultipartFile.fromBytes(
          'fichier',
          octets,
          filename: nom,
          contentType: MediaType('image', nom.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
        ),
      );
    return _decode(await http.Response.fromStream(await _client.send(req).timeout(const Duration(minutes: 2))));
  }

  // --- Mode hors ligne ---

  Future<List<Map<String, dynamic>>> operationsBrutes() async =>
      (await _get('/api/operations') as List).cast<Map<String, dynamic>>();

  /// Données d'une opération : complètes, ou modifiées depuis [depuis] (dateServeur d'un appel précédent).
  Future<Map<String, dynamic>> donnees(int operationId, {String? depuis}) async =>
      await _get('/api/operations/$operationId/donnees', {if (depuis != null) 'depuis': depuis});

  /// Envoi par lot des opérations faites hors ligne.
  Future<Map<String, dynamic>> synchro(List<Map<String, dynamic>> operations) async =>
      await _post('/api/synchro', {'operations': operations});

  Future<Uint8List> telecharger(String chemin) async {
    final r = await _client.get(Uri.parse(url(chemin))).timeout(const Duration(minutes: 2));
    if (r.statusCode >= 400) throw ApiException(r.statusCode, 'Téléchargement impossible : $chemin');
    return r.bodyBytes;
  }

  @override
  Future<List<Pv>> pvs(int operationId) async =>
      (await _get('/api/operations/$operationId/pv') as List).map((p) => Pv.fromJson(p)).toList();

  @override
  Future<Pv> creerPv(
    int operationId,
    DateTime date,
    int? lotId,
    String? observations,
    int? delai, {
    bool avecPhotos = true,
  }) async => Pv.fromJson(
    await _post('/api/operations/$operationId/pv', {
      'dateReception': jourIso(date),
      'lotId': lotId,
      'observations': observations,
      'delaiLeveeJours': delai,
      'avecPhotos': avecPhotos,
    }),
  );

  @override
  Future<List<Plan>> plans(int operationId) async =>
      (await _get('/api/operations/$operationId/plans') as List).map((p) => Plan.fromJson(p)).toList();

  /// Importe un plan (image PNG ou JPEG).
  @override
  Future<Plan> importerPlan(
    int operationId,
    Uint8List octets,
    String nomFichier, {
    required String nom,
    String? batiment,
    String? niveau,
  }) async {
    final req = http.MultipartRequest('POST', _uri('/api/operations/$operationId/plans'))
      ..fields['nom'] = nom
      ..fields['batiment'] = batiment ?? ''
      ..fields['niveau'] = niveau ?? ''
      ..files.add(
        http.MultipartFile.fromBytes(
          'fichier',
          octets,
          filename: nomFichier,
          contentType: MediaType('image', nomFichier.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
        ),
      );
    return Plan.fromJson(_decode(await http.Response.fromStream(await _client.send(req))));
  }

  @override
  Future<void> supprimerPlan(int id) async => _decode(await _client.delete(_uri('/api/plans/$id')));
}
