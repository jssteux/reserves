import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../api.dart';
import '../config.dart';
import 'depot_local.dart';
import 'fichiers.dart';

/// Un élément de la file d'envoi, pour l'écran de synchronisation.
class ElementSynchro {
  final int ordre;
  final String type, etat, reserveUuid;
  final String? message, description;
  final int? numero;
  final DateTime date;
  ElementSynchro(
    this.ordre,
    this.type,
    this.etat,
    this.reserveUuid,
    this.message,
    this.description,
    this.numero,
    this.date,
  );

  String get libelleType => switch (type) {
    'CREER' => 'Création',
    'MODIFIER' => 'Modification',
    'TRANSITION' => 'Changement de statut',
    'SUPPRIMER' => 'Suppression',
    'PHOTO' => 'Photo',
    _ => type,
  };
}

/// Synchronisation entre la base locale et l'API :
/// 1. envoi de la file (par lot, une opération par réserve et par tour, dans l'ordre) ;
/// 2. envoi des photos des réserves déjà connues du serveur, puis purge des originaux ;
/// 3. récupération des changements des opérations téléchargées.
/// Déclenchée après chaque saisie, au retour du réseau, toutes les 2 minutes et au retour dans l'app.
class Synchro extends ChangeNotifier {
  final DepotLocal depot;
  Synchro(this.depot);

  bool enCours = false;
  bool joignable = true;
  int nbEnAttente = 0;
  int nbProblemes = 0;
  DateTime? derniere;
  String? derniereErreur;

  Timer? _differe;
  Timer? _periodique;
  StreamSubscription<List<ConnectivityResult>>? _reseau;

  Api get api => depot.api;
  Database get db => depot.db;

  void demarrer() {
    _periodique = Timer.periodic(const Duration(minutes: 2), (_) => synchroniser());
    _reseau = Connectivity().onConnectivityChanged.listen((etats) {
      if (etats.any((e) => e != ConnectivityResult.none)) synchroniser();
    });
    compter();
    synchroniser();
  }

  @override
  void dispose() {
    _differe?.cancel();
    _periodique?.cancel();
    _reseau?.cancel();
    super.dispose();
  }

  /// Synchronisation différée de quelques secondes (regroupe les saisies rapprochées).
  void planifier() {
    _differe?.cancel();
    _differe = Timer(const Duration(seconds: 2), synchroniser);
    compter();
  }

  Future<void> compter() async {
    final envois = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM envois WHERE etat = 'ATTENTE'")) ?? 0;
    final photos = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM photos_locales')) ?? 0;
    nbEnAttente = envois + photos;
    nbProblemes = Sqflite.firstIntValue(await db.rawQuery("SELECT COUNT(*) FROM envois WHERE etat <> 'ATTENTE'")) ?? 0;
    notifyListeners();
  }

  /// Lance une synchronisation complète. Renvoie false si le serveur n'est pas joignable.
  Future<bool> synchroniser() async {
    if (enCours) return false;
    enCours = true;
    notifyListeners();
    try {
      await _pousser();
      await _envoyerPhotos();
      for (final op in await db.query('operations', columns: ['id'], where: 'telechargee = 1')) {
        await tirer(op['id'] as int);
      }
      joignable = true;
      derniere = DateTime.now();
      derniereErreur = null;
      return true;
    } on ApiException catch (e) {
      joignable = true;
      derniereErreur = e.message;
      return false;
    } catch (e) {
      // Réseau absent ou serveur injoignable : on réessaiera plus tard.
      joignable = false;
      derniereErreur = 'Serveur injoignable';
      return false;
    } finally {
      enCours = false;
      await compter();
    }
  }

  // ------------------------------------------------------------------ Envoi de la file

  Future<void> _pousser() async {
    while (true) {
      final lignes = await db.query('envois', orderBy: 'ordre');
      final bloquees = {
        for (final l in lignes)
          if (l['etat'] != 'ATTENTE') l['reserveUuid'] as String,
      };
      final vues = <String>{};
      final lot = <Map<String, Object?>>[];
      for (final l in lignes) {
        final u = l['reserveUuid'] as String;
        if (bloquees.contains(u) || !vues.add(u)) continue;
        lot.add(l);
      }
      if (lot.isEmpty) return;

      final reponse = await api.synchro([for (final l in lot) _versApi(l)]);
      for (final r in (reponse['resultats'] as List).cast<Map<String, dynamic>>()) {
        final l = lot.firstWhere((x) => x['id'] == r['id']);
        final fiche = r['reserve'] as Map<String, dynamic>?;
        switch (r['statut']) {
          case 'OK':
            await db.delete('envois', where: 'ordre = ?', whereArgs: [l['ordre']]);
            if (fiche != null) {
              await enregistrerFiche(fiche);
              // Les envois suivants de cette réserve partent de la nouvelle version.
              await db.update(
                'envois',
                {'versionAttendue': (fiche['reserve'] as Map)['version']},
                where: "reserveUuid = ? AND etat = 'ATTENTE'",
                whereArgs: [l['reserveUuid']],
              );
            }
          default:
            await db.update(
              'envois',
              {'etat': r['statut'], 'message': r['message'], 'serveur': fiche == null ? null : jsonEncode(fiche)},
              where: 'ordre = ?',
              whereArgs: [l['ordre']],
            );
        }
      }
    }
  }

  static Map<String, dynamic> _versApi(Map<String, Object?> l) {
    final payload = l['payload'] == null ? const <String, dynamic>{} : DepotLocal.dec(l['payload']);
    return {
      'id': l['id'],
      'type': l['type'],
      'operationId': l['operationId'],
      'reserveUuid': l['reserveUuid'],
      'versionAttendue': l['versionAttendue'],
      'forcer': l['forcer'] == 1,
      'auteur': utilisateurCourant,
      'reserve': payload['reserve'],
      'action': payload['action'],
      'commentaire': payload['commentaire'],
    };
  }

  /// Enregistre la fiche renvoyée par le serveur. Si d'autres saisies locales attendent encore,
  /// on ne met à jour que l'identité (id, numéro, version) pour ne pas les écraser.
  Future<void> enregistrerFiche(Map<String, dynamic> fiche, {bool forcer = false}) async {
    final r = fiche['reserve'] as Map<String, dynamic>;
    final uuid = r['uuid'] as String;
    final existante = await db.query('reserves', where: 'uuid = ?', whereArgs: [uuid]);
    final saisiesEnAttente =
        !forcer && (await db.query('envois', where: 'reserveUuid = ?', whereArgs: [uuid], limit: 1)).isNotEmpty;
    if (existante.isNotEmpty && saisiesEnAttente) {
      final locale = DepotLocal.dec(existante.single['json']);
      final lr = locale['reserve'] as Map<String, dynamic>;
      lr
        ..['id'] = r['id']
        ..['numero'] = r['numero']
        ..['version'] = r['version'];
      locale['photos'] = fiche['photos'];
      await db.update('reserves', {'id': r['id'], 'json': jsonEncode(locale)}, where: 'uuid = ?', whereArgs: [uuid]);
      return;
    }
    await db.rawInsert(
      'INSERT INTO reserves(uuid, id, idLocal, operationId, json) VALUES(?, ?, NULL, ?, ?) '
      'ON CONFLICT(uuid) DO UPDATE SET id = excluded.id, operationId = excluded.operationId, json = excluded.json',
      [uuid, r['id'], r['operationId'], jsonEncode(fiche)],
    );
  }

  // ------------------------------------------------------------------ Photos

  Future<void> _envoyerPhotos() async {
    for (final ph in await db.query('photos_locales', orderBy: 'dateAjout')) {
      final ligne = await db.query('reserves', where: 'uuid = ?', whereArgs: [ph['reserveUuid']]);
      if (ligne.isEmpty) {
        await db.delete('photos_locales', where: 'uuid = ?', whereArgs: [ph['uuid']]);
        continue;
      }
      final reserveId = ligne.single['id'] as int?;
      if (reserveId == null) continue; // la réserve n'est pas encore créée sur le serveur
      final chemin = ph['chemin'] as String;
      final octets = await lireFichier(chemin);
      if (octets != null) {
        final photo = await api.envoyerPhoto(
          reserveId,
          octets,
          (ph['nom'] as String?) ?? 'photo.jpg',
          preuveLevee: ph['preuveLevee'] == 1,
          uuid: ph['uuid'] as String,
        );
        final fiche = DepotLocal.dec(ligne.single['json']);
        final photos = (fiche['photos'] as List).cast<Map<String, dynamic>>();
        if (!photos.any((p) => p['uuid'] == photo['uuid'])) photos.add(photo);
        await db.update('reserves', {'json': jsonEncode(fiche)}, where: 'uuid = ?', whereArgs: [ph['reserveUuid']]);
        await _telechargerVignette(photo);
      }
      // Purge : l'original est sur le serveur, on ne garde que la vignette.
      await db.delete('photos_locales', where: 'uuid = ?', whereArgs: [ph['uuid']]);
      await supprimerFichier(chemin);
    }
  }

  Future<void> _telechargerVignette(Map<String, dynamic> photo) async {
    final uuid = photo['uuid'] as String?;
    final url = (photo['vignetteUrl'] ?? photo['url']) as String?;
    if (uuid == null || url == null) return;
    if ((await db.query('vignettes', where: 'photoUuid = ?', whereArgs: [uuid])).isNotEmpty) return;
    try {
      final chemin = depot.cheminVignette(uuid);
      await ecrireFichier(chemin, await api.telecharger(url));
      await db.insert('vignettes', {'photoUuid': uuid, 'chemin': chemin}, conflictAlgorithm: ConflictAlgorithm.replace);
    } on ApiException {
      // Vignette indisponible : la photo sera chargée en ligne.
    }
  }

  // ------------------------------------------------------------------ Récupération

  /// Récupère les données d'une opération : tout si [complet], sinon les changements depuis la dernière fois.
  Future<void> tirer(int operationId, {bool complet = false}) async {
    final op = await db.query('operations', where: 'id = ?', whereArgs: [operationId]);
    final depuis = complet || op.isEmpty || op.single['telechargee'] != 1
        ? null
        : op.single['derniereSynchro'] as String?;
    final d = await api.donnees(operationId, depuis: depuis);
    final plans = (d['plans'] as List).cast<Map<String, dynamic>>();

    await db.transaction((txn) async {
      await txn.rawInsert(
        'INSERT INTO operations(id, json, telechargee) VALUES(?, ?, 1) '
        'ON CONFLICT(id) DO UPDATE SET json = excluded.json, telechargee = 1',
        [operationId, jsonEncode(d['operation'])],
      );
      await txn.delete('lots', where: 'operationId = ?', whereArgs: [operationId]);
      for (final l in (d['lots'] as List).cast<Map<String, dynamic>>()) {
        await txn.insert('lots', {'id': l['id'], 'operationId': operationId, 'json': jsonEncode(l)});
      }
      for (final e in (d['entreprises'] as List).cast<Map<String, dynamic>>()) {
        await txn.insert('entreprises', {
          'id': e['id'],
          'json': jsonEncode(e),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      final ids = plans.map((p) => p['id']).toList();
      await txn.delete(
        'plans',
        where: 'operationId = ? AND id NOT IN (${ids.isEmpty ? 'NULL' : ids.join(',')})',
        whereArgs: [operationId],
      );
      for (final p in plans) {
        await txn.rawInsert(
          'INSERT INTO plans(id, operationId, json) VALUES(?, ?, ?) '
          'ON CONFLICT(id) DO UPDATE SET json = excluded.json',
          [p['id'], operationId, jsonEncode(p)],
        );
      }
    });

    final recues = (d['reserves'] as List).cast<Map<String, dynamic>>();
    for (final fiche in recues) {
      await enregistrerFiche(fiche);
    }
    final enAttente = {
      for (final r in await db.rawQuery('SELECT DISTINCT reserveUuid FROM envois')) r['reserveUuid'] as String,
    };
    for (final uuid in (d['reservesSupprimees'] as List).cast<String>()) {
      if (!enAttente.contains(uuid)) await db.delete('reserves', where: 'uuid = ?', whereArgs: [uuid]);
    }
    if (depuis == null) {
      // Téléchargement complet : on retire les réserves disparues du serveur (sauf saisies locales en attente).
      final connues = recues.map((f) => (f['reserve'] as Map)['uuid'] as String).toSet();
      for (final l in await db.query(
        'reserves',
        columns: ['uuid', 'id'],
        where: 'operationId = ?',
        whereArgs: [operationId],
      )) {
        final u = l['uuid'] as String;
        if (l['id'] != null && !connues.contains(u) && !enAttente.contains(u)) {
          await db.delete('reserves', where: 'uuid = ?', whereArgs: [u]);
        }
      }
    }
    await db.update('operations', {'derniereSynchro': d['dateServeur']}, where: 'id = ?', whereArgs: [operationId]);

    // Fichiers : images des plans et vignettes des photos, pour consultation hors ligne.
    for (final p in await db.query('plans', where: 'operationId = ?', whereArgs: [operationId])) {
      if (p['chemin'] != null && await lireFichier(p['chemin'] as String) != null) continue;
      try {
        final chemin = depot.cheminPlan(p['id'] as int);
        await ecrireFichier(chemin, await api.telecharger(DepotLocal.dec(p['json'])['imageUrl'] as String));
        await db.update('plans', {'chemin': chemin}, where: 'id = ?', whereArgs: [p['id']]);
      } on ApiException {
        // image indisponible : elle sera chargée en ligne
      }
    }
    for (final fiche in recues) {
      for (final photo in (fiche['photos'] as List).cast<Map<String, dynamic>>()) {
        await _telechargerVignette(photo);
      }
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ Écran de synchronisation

  Future<List<ElementSynchro>> elements() async {
    final fiches = {
      for (final r in await db.query('reserves', columns: ['uuid', 'json']))
        r['uuid'] as String: DepotLocal.dec(r['json'])['reserve'] as Map<String, dynamic>,
    };
    return [
      for (final l in await db.query('envois', orderBy: 'ordre'))
        ElementSynchro(
          l['ordre'] as int,
          l['type'] as String,
          l['etat'] as String,
          l['reserveUuid'] as String,
          l['message'] as String?,
          fiches[l['reserveUuid']]?['description'] as String? ?? _descriptionServeur(l['serveur']),
          fiches[l['reserveUuid']]?['numero'] as int?,
          DateTime.parse(l['date'] as String),
        ),
      for (final ph in await db.query('photos_locales', orderBy: 'dateAjout'))
        ElementSynchro(
          -1,
          'PHOTO',
          'ATTENTE',
          ph['reserveUuid'] as String,
          null,
          fiches[ph['reserveUuid']]?['description'] as String?,
          fiches[ph['reserveUuid']]?['numero'] as int?,
          DateTime.parse(ph['dateAjout'] as String),
        ),
    ];
  }

  static String? _descriptionServeur(Object? serveur) =>
      serveur == null ? null : (DepotLocal.dec(serveur)['reserve'] as Map)['description'] as String?;

  /// Conflit ou erreur : on abandonne les saisies locales de cette réserve et on reprend la version du serveur.
  Future<void> garderVersionServeur(int ordre) async {
    final l = (await db.query('envois', where: 'ordre = ?', whereArgs: [ordre])).single;
    final uuid = l['reserveUuid'] as String;
    await db.delete('envois', where: 'reserveUuid = ?', whereArgs: [uuid]);
    if (l['serveur'] != null) {
      await enregistrerFiche(DepotLocal.dec(l['serveur']), forcer: true);
    } else if (l['type'] == 'CREER') {
      await db.delete('reserves', where: 'uuid = ?', whereArgs: [uuid]);
    }
    await compter();
    planifier();
  }

  /// Refus : on renvoie la même saisie (par exemple après une correction du serveur).
  Future<void> reessayer(int ordre) async {
    await db.update('envois', {'etat': 'ATTENTE', 'message': null}, where: 'ordre = ?', whereArgs: [ordre]);
    await compter();
    await synchroniser();
  }

  /// Conflit : on renvoie la version de l'appareil, qui remplace celle du serveur.
  Future<void> garderMaVersion(int ordre) async {
    await db.update(
      'envois',
      {'etat': 'ATTENTE', 'forcer': 1, 'message': null},
      where: 'ordre = ?',
      whereArgs: [ordre],
    );
    await compter();
    await synchroniser();
  }
}
