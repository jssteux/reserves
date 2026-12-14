import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);
  @override
  String toString() => message;
}

/// Client REST de l'API Java.
class Api {
  Api._();
  static final instance = Api._();

  final _client = http.Client();

  String url(String path) => '$apiUrl$path';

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

  Future<dynamic> _get(String path, [Map<String, dynamic>? q]) async => _decode(await _client.get(_uri(path, q)));
  Future<dynamic> _post(String path, Object body) async =>
      _decode(await _client.post(_uri(path), headers: _json, body: jsonEncode(body)));
  Future<dynamic> _put(String path, Object body) async =>
      _decode(await _client.put(_uri(path), headers: _json, body: jsonEncode(body)));

  Future<List<Operation>> operations() async =>
      (await _get('/api/operations') as List).map((o) => Operation.fromJson(o)).toList();

  Future<Operation> creerOperation(String nom, String? adresse, String? maitreOuvrage, DateTime? reception) async =>
      Operation.fromJson(
        await _post('/api/operations', {
          'nom': nom,
          'adresse': adresse,
          'maitreOuvrage': maitreOuvrage,
          'dateReception': reception == null ? null : jourIso(reception),
        }),
      );

  Future<TableauDeBord> tableauDeBord(int operationId) async =>
      TableauDeBord.fromJson(await _get('/api/operations/$operationId/tableau-de-bord'));

  Future<List<Lot>> lots(int operationId) async =>
      (await _get('/api/operations/$operationId/lots') as List).map((l) => Lot.fromJson(l)).toList();

  Future<List<Entreprise>> entreprises() async =>
      (await _get('/api/entreprises') as List).map((e) => Entreprise.fromJson(e)).toList();

  Future<List<Reserve>> reserves(int operationId, FiltresReserves f) async =>
      (await _get('/api/operations/$operationId/reserves', f.toQuery()) as List)
          .map((r) => Reserve.fromJson(r))
          .toList();

  Future<ReserveDetail> reserve(int id) async => ReserveDetail.fromJson(await _get('/api/reserves/$id'));

  Future<ReserveDetail> creerReserve(int operationId, ReserveInput in_) async =>
      ReserveDetail.fromJson(await _post('/api/operations/$operationId/reserves', in_.toJson()));

  Future<ReserveDetail> modifierReserve(int id, ReserveInput in_) async =>
      ReserveDetail.fromJson(await _put('/api/reserves/$id', in_.toJson()));

  Future<void> supprimerReserve(int id) async => _decode(await _client.delete(_uri('/api/reserves/$id')));

  Future<ReserveDetail> transition(int id, ActionReserve action, String? commentaire) async => ReserveDetail.fromJson(
    await _post('/api/reserves/$id/transitions', {
      'action': action.name,
      'auteur': utilisateurCourant,
      'commentaire': commentaire,
    }),
  );

  Future<void> ajouterPhoto(int reserveId, Uint8List octets, String nom, {bool preuveLevee = false}) async {
    final req = http.MultipartRequest('POST', _uri('/api/reserves/$reserveId/photos'))
      ..fields['preuveLevee'] = '$preuveLevee'
      ..files.add(
        http.MultipartFile.fromBytes(
          'fichier',
          octets,
          filename: nom,
          contentType: MediaType('image', nom.toLowerCase().endsWith('.png') ? 'png' : 'jpeg'),
        ),
      );
    _decode(await http.Response.fromStream(await _client.send(req)));
  }

  Future<List<Pv>> pvs(int operationId) async =>
      (await _get('/api/operations/$operationId/pv') as List).map((p) => Pv.fromJson(p)).toList();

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

  Future<List<Plan>> plans(int operationId) async =>
      (await _get('/api/operations/$operationId/plans') as List).map((p) => Plan.fromJson(p)).toList();

  /// Importe un plan (image PNG ou JPEG).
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

  Future<void> supprimerPlan(int id) async => _decode(await _client.delete(_uri('/api/plans/$id')));
}
