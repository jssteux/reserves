import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../api.dart';
import '../config.dart';
import '../models.dart';
import 'depot.dart';
import 'fichiers.dart';
import 'synchro.dart';
import 'workflow.dart' as wf;

/// Dépôt du mode hors ligne : les écrans lisent et écrivent dans une base SQLite sur l'appareil.
/// Chaque écriture est ajoutée à une file d'envoi, que [Synchro] transmet à l'API dès que possible.
class DepotLocal implements Depot {
  final Api api;
  final Database db;

  /// Dossier de l'application où sont rangés la base, les photos, les vignettes et les plans.
  final String dossier;
  late final Synchro synchro = Synchro(this);

  static const _uuid = Uuid();

  DepotLocal._(this.api, this.db, this.dossier);

  static Future<DepotLocal> ouvrir({required String dossier, DatabaseFactory? fabrique, Api? api}) async {
    final db = await (fabrique ?? databaseFactory).openDatabase(
      p.join(dossier, 'reserves.db'),
      options: OpenDatabaseOptions(version: 1, onCreate: _creerSchema),
    );
    return DepotLocal._(api ?? Api.instance, db, dossier);
  }

  static Future<void> _creerSchema(Database db, int version) async {
    final b = db.batch()
      ..execute(
        'CREATE TABLE operations(id INTEGER PRIMARY KEY, json TEXT NOT NULL, '
        'telechargee INTEGER NOT NULL DEFAULT 0, derniereSynchro TEXT)',
      )
      ..execute('CREATE TABLE lots(id INTEGER PRIMARY KEY, operationId INTEGER NOT NULL, json TEXT NOT NULL)')
      ..execute('CREATE TABLE entreprises(id INTEGER PRIMARY KEY, json TEXT NOT NULL)')
      ..execute(
        'CREATE TABLE plans(id INTEGER PRIMARY KEY, operationId INTEGER NOT NULL, json TEXT NOT NULL, chemin TEXT)',
      )
      // json : la fiche complète (réserve, photos envoyées, historique), telle que renvoyée par l'API
      // puis modifiée sur place hors ligne. id = id serveur (null avant envoi), idLocal = id négatif provisoire.
      ..execute(
        'CREATE TABLE reserves(uuid TEXT PRIMARY KEY, id INTEGER, idLocal INTEGER, '
        'operationId INTEGER NOT NULL, json TEXT NOT NULL)',
      )
      ..execute(
        'CREATE TABLE photos_locales(uuid TEXT PRIMARY KEY, reserveUuid TEXT NOT NULL, chemin TEXT NOT NULL, '
        'nom TEXT, preuveLevee INTEGER NOT NULL, dateAjout TEXT NOT NULL)',
      )
      ..execute('CREATE TABLE vignettes(photoUuid TEXT PRIMARY KEY, chemin TEXT NOT NULL)')
      // File d'envoi. etat : ATTENTE, CONFLIT ou ERREUR.
      ..execute(
        'CREATE TABLE envois(ordre INTEGER PRIMARY KEY AUTOINCREMENT, id TEXT NOT NULL UNIQUE, '
        'type TEXT NOT NULL, reserveUuid TEXT NOT NULL, operationId INTEGER, payload TEXT, '
        'versionAttendue INTEGER, forcer INTEGER NOT NULL DEFAULT 0, etat TEXT NOT NULL DEFAULT \'ATTENTE\', '
        'message TEXT, serveur TEXT, date TEXT NOT NULL)',
      );
    await b.commit(noResult: true);
  }

  @override
  bool get horsLigne => true;

  static Map<String, dynamic> dec(Object? json) => jsonDecode(json as String) as Map<String, dynamic>;

  String cheminPhoto(String uuid, String nom) =>
      p.join(dossier, 'photos', '$uuid${p.extension(nom).isEmpty ? '.jpg' : p.extension(nom)}');
  String cheminVignette(String photoUuid) => p.join(dossier, 'vignettes', '$photoUuid.jpg');
  String cheminPlan(int planId) => p.join(dossier, 'plans', '$planId.img');

  // ---------------------------------------------------------------- Opérations

  @override
  Future<List<Operation>> operations() async {
    try {
      // On garde la liste du serveur pour la retrouver hors ligne.
      final brut = await api.operationsBrutes();
      final b = db.batch();
      for (final o in brut) {
        b.rawInsert(
          'INSERT INTO operations(id, json) VALUES(?, ?) ON CONFLICT(id) DO UPDATE SET json = excluded.json',
          [o['id'], jsonEncode(o)],
        );
      }
      await b.commit(noResult: true);
    } catch (_) {
      // Hors ligne : liste enregistrée.
    }
    final lignes = await db.query('operations', orderBy: 'id');
    final resultat = <Operation>[];
    for (final l in lignes) {
      final o = dec(l['json']);
      if (l['telechargee'] == 1) {
        o['_telechargee'] = true;
        o['compteurs'] = compteurs((await _fiches(o['id'] as int)).map((f) => f['reserve'] as Map<String, dynamic>));
      }
      resultat.add(Operation.fromJson(o));
    }
    return resultat;
  }

  Future<bool> estTelechargee(int operationId) async =>
      (await db.query('operations', where: 'id = ? AND telechargee = 1', whereArgs: [operationId])).isNotEmpty;

  /// Télécharge l'opération pour le travail hors ligne : données, plans et vignettes des photos.
  Future<void> telecharger(int operationId) => synchro.tirer(operationId, complet: true);

  @override
  Future<Operation> creerOperation(String nom, String? adresse, String? maitreOuvrage, DateTime? reception) =>
      api.creerOperation(nom, adresse, maitreOuvrage, reception);

  @override
  Future<TableauDeBord> tableauDeBord(int operationId) async {
    final op = dec((await db.query('operations', where: 'id = ?', whereArgs: [operationId])).single['json']);
    final rs = (await _fiches(operationId)).map((f) => f['reserve'] as Map<String, dynamic>).toList();
    op['compteurs'] = compteurs(rs);
    Map<String, dynamic> ligne(Object? id, String libelle, Iterable<Map<String, dynamic>> sel) => {
      'id': id,
      'libelle': libelle,
      ...compteurs(sel),
    };
    final parLot = [
      for (final l in await lots(operationId)) ligne(l.id, l.libelle, rs.where((r) => r['lotId'] == l.id)),
    ];
    final entreprises = <int, String>{
      for (final r in rs)
        if (r['entrepriseId'] != null) r['entrepriseId'] as int: (r['entrepriseNom'] ?? '') as String,
    };
    final parEntreprise = [
      for (final e in entreprises.entries) ligne(e.key, e.value, rs.where((r) => r['entrepriseId'] == e.key)),
    ]..sort((a, b) => (b['nonSoldees'] as int).compareTo(a['nonSoldees'] as int));
    return TableauDeBord.fromJson({'operation': op, 'parLot': parLot, 'parEntreprise': parEntreprise});
  }

  static Map<String, dynamic> compteurs(Iterable<Map<String, dynamic>> rs) {
    final l = rs.toList();
    final validees = l.where((r) => r['statut'] == Statut.VALIDEE.name).length;
    return {
      'total': l.length,
      'nonSoldees': l.length - validees,
      'enRetard': l.where(wf.estEnRetard).length,
      'aValider': l.where((r) => r['statut'] == Statut.LEVEE.name).length,
      'validees': validees,
    };
  }

  // ---------------------------------------------------------------- Référentiels

  @override
  Future<List<Lot>> lots(int operationId) async => [
    for (final l in await db.query('lots', where: 'operationId = ?', whereArgs: [operationId]))
      Lot.fromJson(dec(l['json'])),
  ]..sort((a, b) => (a.numero ?? '').compareTo(b.numero ?? ''));

  @override
  Future<List<Entreprise>> entreprises() async =>
      [for (final e in await db.query('entreprises')) Entreprise.fromJson(dec(e['json']))]
        ..sort((a, b) => a.raisonSociale.compareTo(b.raisonSociale));

  @override
  Future<List<Plan>> plans(int operationId) async {
    final rs = (await _fiches(operationId)).map((f) => f['reserve'] as Map<String, dynamic>).toList();
    return [
      for (final l in await db.query('plans', where: 'operationId = ?', whereArgs: [operationId]))
        Plan.fromJson({
          ...dec(l['json']),
          '_cheminLocal': l['chemin'],
          'nbReserves': rs.where((r) => r['planId'] == l['id']).length,
          'nbNonSoldees': rs.where((r) => r['planId'] == l['id'] && r['statut'] != Statut.VALIDEE.name).length,
        }),
    ];
  }

  @override
  Future<Plan> importerPlan(
    int operationId,
    Uint8List octets,
    String nomFichier, {
    required String nom,
    String? batiment,
    String? niveau,
  }) async {
    final plan = await api.importerPlan(operationId, octets, nomFichier, nom: nom, batiment: batiment, niveau: niveau);
    await synchro.tirer(operationId);
    return plan;
  }

  @override
  Future<void> supprimerPlan(int id) async {
    final l = await db.query('plans', where: 'id = ?', whereArgs: [id]);
    await api.supprimerPlan(id);
    if (l.isNotEmpty) await synchro.tirer(l.single['operationId'] as int);
  }

  // PV : génération côté serveur, connexion nécessaire.
  @override
  Future<List<Pv>> pvs(int operationId) => api.pvs(operationId);

  @override
  Future<Pv> creerPv(
    int operationId,
    DateTime date,
    int? lotId,
    String? observations,
    int? delai, {
    bool avecPhotos = true,
  }) => api.creerPv(operationId, date, lotId, observations, delai, avecPhotos: avecPhotos);

  // ---------------------------------------------------------------- Réserves (lecture)

  /// Fiches des réserves d'une opération, enrichies de l'état local (photos non envoyées, en attente d'envoi).
  Future<List<Map<String, dynamic>>> _fiches(int operationId) async {
    final lignes = await db.query('reserves', where: 'operationId = ?', whereArgs: [operationId]);
    final contexte = await _contexte();
    return [for (final l in lignes) _enrichir(dec(l['json']), contexte)];
  }

  Future<_Contexte> _contexte() async {
    final enAttente = <String>{
      for (final r in await db.rawQuery('SELECT DISTINCT reserveUuid FROM envois')) r['reserveUuid'] as String,
      for (final r in await db.rawQuery('SELECT DISTINCT reserveUuid FROM photos_locales')) r['reserveUuid'] as String,
    };
    final photos = <String, List<Map<String, Object?>>>{};
    for (final ph in await db.query('photos_locales', orderBy: 'dateAjout')) {
      photos.putIfAbsent(ph['reserveUuid'] as String, () => []).add(ph);
    }
    final vignettes = {for (final v in await db.query('vignettes')) v['photoUuid'] as String: v['chemin'] as String};
    return _Contexte(enAttente, photos, vignettes);
  }

  Map<String, dynamic> _enrichir(Map<String, dynamic> fiche, _Contexte c) {
    final r = fiche['reserve'] as Map<String, dynamic>;
    final uuid = r['uuid'] as String;
    r['_enAttente'] = c.enAttente.contains(uuid);
    r['enRetard'] = wf.estEnRetard(r);
    r['actionsPossibles'] = wf
        .actionsPossibles(Statut.values.byName(r['statut'] as String))
        .map((a) => a.name)
        .toList();
    fiche['photos'] = [
      for (final ph in (fiche['photos'] as List).cast<Map<String, dynamic>>())
        {...ph, '_cheminVignette': c.vignettes[ph['uuid']]},
      for (final ph in c.photos[uuid] ?? const <Map<String, Object?>>[])
        {
          'id': null,
          'uuid': ph['uuid'],
          'preuveLevee': ph['preuveLevee'] == 1,
          'dateAjout': ph['dateAjout'],
          '_cheminLocal': ph['chemin'],
        },
    ];
    return fiche;
  }

  @override
  Future<List<Reserve>> reserves(int operationId, FiltresReserves f) async {
    final q = f.q.trim().toLowerCase();
    final liste = [
      for (final fiche in await _fiches(operationId))
        if (_garder(fiche['reserve'] as Map<String, dynamic>, f, q)) Reserve.fromJson(fiche['reserve']),
    ];
    // Réserves numérotées d'abord, puis les nouvelles (pas encore numérotées par le serveur).
    liste.sort((a, b) {
      if ((a.numero == 0) != (b.numero == 0)) return a.numero == 0 ? 1 : -1;
      if (a.numero != b.numero) return a.numero.compareTo(b.numero);
      return (a.dateCreation ?? DateTime(0)).compareTo(b.dateCreation ?? DateTime(0));
    });
    return liste;
  }

  static bool _garder(Map<String, dynamic> r, FiltresReserves f, String q) {
    final statut = Statut.values.byName(r['statut'] as String);
    if (f.lotId != null && r['lotId'] != f.lotId) return false;
    if (f.entrepriseId != null && r['entrepriseId'] != f.entrepriseId) return false;
    if (f.planId != null && r['planId'] != f.planId) return false;
    if (f.statuts.isNotEmpty && !f.statuts.contains(statut)) return false;
    if (f.phase != null && r['phase'] != f.phase!.name) return false;
    if (f.enRetard && r['enRetard'] != true) return false;
    if (f.nonSoldees && statut == Statut.VALIDEE) return false;
    if (q.isNotEmpty) {
      final texte = '${r['description']} ${(r['localisation'] as Map?)?['libelle'] ?? ''}'.toLowerCase();
      if (!texte.contains(q)) return false;
    }
    return true;
  }

  Future<Map<String, Object?>> _ligneParId(int id) async {
    final l = await db.query('reserves', where: 'id = ? OR idLocal = ?', whereArgs: [id, id]);
    if (l.isEmpty) throw ApiException(404, 'Réserve introuvable sur cet appareil');
    return l.first;
  }

  @override
  Future<ReserveDetail> reserve(int id) async =>
      ReserveDetail.fromJson(_enrichir(dec((await _ligneParId(id))['json']), await _contexte()));

  // ---------------------------------------------------------------- Réserves (écriture)

  Future<void> _appliquerSaisie(Map<String, dynamic> r, ReserveInput in_) async {
    final lot = dec((await db.query('lots', where: 'id = ?', whereArgs: [in_.lotId])).single['json']);
    Map<String, dynamic>? entreprise;
    if (in_.entrepriseId != null) {
      final e = await db.query('entreprises', where: 'id = ?', whereArgs: [in_.entrepriseId]);
      if (e.isNotEmpty) entreprise = dec(e.single['json']);
    }
    final loc = in_.localisation.toJson();
    loc['libelle'] = [
      loc['batiment'],
      loc['niveau'],
      loc['local'],
      loc['piece'],
    ].where((s) => s != null && '$s'.trim().isNotEmpty).join(' / ');
    r
      ..['description'] = in_.description
      ..['lotId'] = lot['id']
      ..['lotLibelle'] = lot['numero'] == null ? lot['nom'] : '${lot['numero']} - ${lot['nom']}'
      ..['entrepriseId'] = entreprise?['id'] ?? lot['entrepriseId']
      ..['entrepriseNom'] = entreprise?['raisonSociale'] ?? lot['entrepriseNom']
      ..['localisation'] = loc
      ..['gravite'] = in_.gravite.name
      ..['phase'] = in_.phase.name
      ..['echeance'] = in_.toJson()['echeance']
      ..['planId'] = in_.planId
      ..['planX'] = in_.planX
      ..['planY'] = in_.planY;
  }

  Map<String, dynamic> _historique(Statut? avant, Statut apres, String? commentaire) => {
    'date': DateTime.now().toUtc().toIso8601String(),
    'statutAvant': avant?.name,
    'statutApres': apres.name,
    'auteur': utilisateurCourant,
    'commentaire': commentaire,
  };

  @override
  Future<ReserveDetail> creerReserve(int operationId, ReserveInput in_) async {
    final uuid = _uuid.v4();
    final min = (await db.rawQuery('SELECT MIN(idLocal) AS m FROM reserves')).single['m'] as int?;
    final idLocal = (min == null || min > 0) ? -1 : min - 1;
    final r = <String, dynamic>{
      'id': idLocal,
      'operationId': operationId,
      'numero': 0,
      'uuid': uuid,
      'version': null,
      'statut': Statut.OUVERTE.name,
      'dateCreation': DateTime.now().toUtc().toIso8601String(),
      'dateLevee': null,
      'dateValidation': null,
    };
    await _appliquerSaisie(r, in_);
    final fiche = {
      'reserve': r,
      'photos': <Map<String, dynamic>>[],
      'historique': [_historique(null, Statut.OUVERTE, 'Création de la réserve (sur le terrain)')],
    };
    await db.transaction((txn) async {
      await txn.insert('reserves', {
        'uuid': uuid,
        'id': null,
        'idLocal': idLocal,
        'operationId': operationId,
        'json': jsonEncode(fiche),
      });
      await _ajouterEnvoi(txn, 'CREER', uuid, operationId, payload: {'reserve': _saisieApi(in_, uuid)});
    });
    synchro.planifier();
    return reserve(idLocal);
  }

  static Map<String, dynamic> _saisieApi(ReserveInput in_, String? uuid) => {
    ...in_.toJson(),
    if (uuid != null) 'uuid': uuid,
  };

  @override
  Future<ReserveDetail> modifierReserve(int id, ReserveInput in_) async {
    final ligne = await _ligneParId(id);
    final fiche = dec(ligne['json']);
    final r = fiche['reserve'] as Map<String, dynamic>;
    await _appliquerSaisie(r, in_);
    await db.transaction((txn) async {
      await txn.update('reserves', {'json': jsonEncode(fiche)}, where: 'uuid = ?', whereArgs: [r['uuid']]);
      await _ajouterEnvoi(
        txn,
        'MODIFIER',
        r['uuid'] as String,
        r['operationId'] as int,
        payload: {'reserve': _saisieApi(in_, null)},
        version: r['version'] as int?,
      );
    });
    synchro.planifier();
    return reserve(id);
  }

  @override
  Future<ReserveDetail> transition(int id, ActionReserve action, String? commentaire) async {
    final ligne = await _ligneParId(id);
    final fiche = dec(ligne['json']);
    final r = fiche['reserve'] as Map<String, dynamic>;
    final avant = Statut.values.byName(r['statut'] as String);
    final apres = wf.statutCible(avant, action);
    if (apres == null) throw ApiException(409, 'Action ${action.libelle} impossible depuis le statut ${avant.libelle}');
    if (action == ActionReserve.REFUSER && (commentaire == null || commentaire.trim().isEmpty)) {
      throw ApiException(400, 'Un motif est obligatoire pour refuser une levée');
    }
    final maintenant = DateTime.now().toUtc().toIso8601String();
    r['statut'] = apres.name;
    switch (action) {
      case ActionReserve.LEVER:
        r['dateLevee'] = maintenant;
      case ActionReserve.VALIDER:
        r['dateValidation'] = maintenant;
      case ActionReserve.ROUVRIR:
        r['dateLevee'] = null;
        r['dateValidation'] = null;
      default:
    }
    (fiche['historique'] as List).add(_historique(avant, apres, commentaire));
    await db.transaction((txn) async {
      await txn.update('reserves', {'json': jsonEncode(fiche)}, where: 'uuid = ?', whereArgs: [r['uuid']]);
      await _ajouterEnvoi(
        txn,
        'TRANSITION',
        r['uuid'] as String,
        r['operationId'] as int,
        payload: {'action': action.name, 'commentaire': commentaire},
        version: r['version'] as int?,
      );
    });
    synchro.planifier();
    return reserve(id);
  }

  @override
  Future<void> supprimerReserve(int id) async {
    final ligne = await _ligneParId(id);
    final r = dec(ligne['json'])['reserve'] as Map<String, dynamic>;
    final uuid = r['uuid'] as String;
    if (r['datePv'] != null) {
      throw StateError('La réserve n°${r['numero']} figure dans un PV de réception : elle ne peut pas être supprimée.');
    }
    final photos = await db.query('photos_locales', where: 'reserveUuid = ?', whereArgs: [uuid]);
    await db.transaction((txn) async {
      final jamaisEnvoyee = ligne['id'] == null;
      await txn.delete('envois', where: 'reserveUuid = ?', whereArgs: [uuid]);
      if (!jamaisEnvoyee) {
        await _ajouterEnvoi(txn, 'SUPPRIMER', uuid, r['operationId'] as int, version: r['version'] as int?);
      }
      await txn.delete('photos_locales', where: 'reserveUuid = ?', whereArgs: [uuid]);
      await txn.delete('reserves', where: 'uuid = ?', whereArgs: [uuid]);
    });
    for (final ph in photos) {
      await supprimerFichier(ph['chemin'] as String?);
    }
    synchro.planifier();
  }

  @override
  Future<void> ajouterPhoto(int reserveId, Uint8List octets, String nom, {bool preuveLevee = false}) async {
    final ligne = await _ligneParId(reserveId);
    final uuid = _uuid.v4();
    final chemin = cheminPhoto(uuid, nom);
    await ecrireFichier(chemin, octets);
    await db.insert('photos_locales', {
      'uuid': uuid,
      'reserveUuid': ligne['uuid'],
      'chemin': chemin,
      'nom': nom,
      'preuveLevee': preuveLevee ? 1 : 0,
      'dateAjout': DateTime.now().toUtc().toIso8601String(),
    });
    synchro.planifier();
  }

  /// Ajoute une opération à la file d'envoi. Une modification en attente pour la même réserve
  /// est mise à jour plutôt que dupliquée.
  Future<void> _ajouterEnvoi(
    DatabaseExecutor txn,
    String type,
    String reserveUuid,
    int operationId, {
    Map<String, dynamic>? payload,
    int? version,
  }) async {
    if (type == 'MODIFIER') {
      final enAttente = await txn.query(
        'envois',
        where: "reserveUuid = ? AND etat = 'ATTENTE' AND type IN ('CREER', 'MODIFIER')",
        whereArgs: [reserveUuid],
        orderBy: 'ordre DESC',
        limit: 1,
      );
      if (enAttente.isNotEmpty) {
        final existant = dec(enAttente.single['payload']);
        final saisie = Map<String, dynamic>.from(payload!['reserve'] as Map);
        if ((existant['reserve'] as Map?)?['uuid'] != null) saisie['uuid'] = (existant['reserve'] as Map)['uuid'];
        await txn.update(
          'envois',
          {
            'payload': jsonEncode({'reserve': saisie}),
          },
          where: 'ordre = ?',
          whereArgs: [enAttente.single['ordre']],
        );
        return;
      }
    }
    await txn.insert('envois', {
      'id': _uuid.v4(),
      'type': type,
      'reserveUuid': reserveUuid,
      'operationId': operationId,
      'payload': payload == null ? null : jsonEncode(payload),
      'versionAttendue': version,
      'date': DateTime.now().toUtc().toIso8601String(),
    });
  }
}

class _Contexte {
  final Set<String> enAttente;
  final Map<String, List<Map<String, Object?>>> photos;
  final Map<String, String> vignettes;
  _Contexte(this.enAttente, this.photos, this.vignettes);
}
