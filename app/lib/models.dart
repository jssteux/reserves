DateTime? _date(dynamic v) => v == null ? null : DateTime.parse(v as String);

String? _jour(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum Statut {
  OUVERTE('Ouverte'),
  EN_COURS('En cours'),
  LEVEE('Levée, à valider'),
  VALIDEE('Validée'),
  REFUSEE('Levée refusée');

  final String libelle;
  const Statut(this.libelle);
}

enum Gravite {
  MINEURE('Mineure'),
  MAJEURE('Majeure'),
  BLOQUANTE('Bloquante');

  final String libelle;
  const Gravite(this.libelle);
}

enum Phase {
  OPR('OPR'),
  RECEPTION('Réception'),
  GPA('GPA');

  final String libelle;
  const Phase(this.libelle);
}

enum ActionReserve {
  DEMARRER('Prendre en charge'),
  LEVER('Déclarer levée'),
  VALIDER('Valider la levée'),
  REFUSER('Refuser la levée'),
  ROUVRIR('Rouvrir');

  final String libelle;
  const ActionReserve(this.libelle);
}

T _enum<T extends Enum>(List<T> values, dynamic name) => values.byName(name as String);

class Compteurs {
  final int total, nonSoldees, enRetard, aValider, validees;
  Compteurs.fromJson(Map<String, dynamic> j)
    : total = j['total'],
      nonSoldees = j['nonSoldees'],
      enRetard = j['enRetard'],
      aValider = j['aValider'],
      validees = j['validees'];

  double get avancement => total == 0 ? 1 : validees / total;
}

class Operation {
  final int id;
  final String nom;
  final String? adresse, maitreOuvrage;
  final DateTime? dateReception, finGpa;
  final Compteurs compteurs;

  /// Disponible hors ligne sur cet appareil.
  final bool telechargee;

  Operation.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      nom = j['nom'],
      adresse = j['adresse'],
      maitreOuvrage = j['maitreOuvrage'],
      dateReception = _date(j['dateReception']),
      finGpa = _date(j['finGpa']),
      compteurs = Compteurs.fromJson(j['compteurs']),
      telechargee = j['_telechargee'] ?? false;
}

class Entreprise {
  final int id;
  final String raisonSociale;
  final String? contact, email, telephone;
  Entreprise.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      raisonSociale = j['raisonSociale'],
      contact = j['contact'],
      email = j['email'],
      telephone = j['telephone'];
}

class Lot {
  final int id;
  final String? numero;
  final String nom;
  final int? entrepriseId;
  final String? entrepriseNom;
  Lot.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      numero = j['numero'],
      nom = j['nom'],
      entrepriseId = j['entrepriseId'],
      entrepriseNom = j['entrepriseNom'];

  String get libelle => numero == null ? nom : '$numero - $nom';
}

class Localisation {
  final String? batiment, niveau, local, piece;
  final String libelle;
  const Localisation({this.batiment, this.niveau, this.local, this.piece, this.libelle = ''});
  Localisation.fromJson(Map<String, dynamic> j)
    : batiment = j['batiment'],
      niveau = j['niveau'],
      local = j['local'],
      piece = j['piece'],
      libelle = j['libelle'] ?? '';
  Map<String, dynamic> toJson() => {'batiment': batiment, 'niveau': niveau, 'local': local, 'piece': piece};
}

class Reserve {
  final int id, operationId, numero;
  final String description;
  final int lotId;
  final String lotLibelle;
  final int? entrepriseId;
  final String? entrepriseNom;
  final Localisation localisation;
  final Gravite gravite;
  final Phase phase;
  final Statut statut;
  final DateTime? echeance, dateCreation, dateLevee, dateValidation;
  final bool enRetard;
  final List<ActionReserve> actionsPossibles;

  /// Position sur un plan, en coordonnées relatives (0 à 1).
  final int? planId;
  final double? planX, planY;

  bool get estPlacee => planId != null && planX != null && planY != null;

  final String? uuid;
  final int? version;

  /// Date du premier PV de réception qui cite la réserve : elle ne peut alors plus être supprimée.
  final DateTime? datePv;

  /// Modifications faites sur l'appareil et pas encore envoyées au serveur.
  final bool enAttente;

  /// Numéro affiché : attribué par le serveur à la synchronisation.
  String get numeroAffiche => numero > 0 ? '$numero' : 'Nouv.';

  Reserve.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      operationId = j['operationId'],
      numero = j['numero'],
      description = j['description'],
      lotId = j['lotId'],
      lotLibelle = j['lotLibelle'],
      entrepriseId = j['entrepriseId'],
      entrepriseNom = j['entrepriseNom'],
      localisation = Localisation.fromJson(j['localisation']),
      gravite = _enum(Gravite.values, j['gravite']),
      phase = _enum(Phase.values, j['phase']),
      statut = _enum(Statut.values, j['statut']),
      echeance = _date(j['echeance']),
      dateCreation = _date(j['dateCreation']),
      dateLevee = _date(j['dateLevee']),
      dateValidation = _date(j['dateValidation']),
      enRetard = j['enRetard'],
      actionsPossibles = (j['actionsPossibles'] as List).map((a) => _enum(ActionReserve.values, a)).toList(),
      planId = j['planId'],
      planX = (j['planX'] as num?)?.toDouble(),
      planY = (j['planY'] as num?)?.toDouble(),
      uuid = j['uuid'],
      version = j['version'],
      datePv = j['datePv'] == null ? null : DateTime.parse(j['datePv']),
      enAttente = j['_enAttente'] ?? false;
}

class Plan {
  final int id, operationId;
  final String nom;
  final String? batiment, niveau;
  final int largeur, hauteur;
  final String imageUrl;
  final int nbReserves, nbNonSoldees;

  /// Image du plan enregistrée sur l'appareil (mode hors ligne).
  final String? cheminLocal;

  Plan.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      operationId = j['operationId'],
      nom = j['nom'],
      batiment = j['batiment'],
      niveau = j['niveau'],
      largeur = j['largeur'],
      hauteur = j['hauteur'],
      imageUrl = j['imageUrl'],
      nbReserves = j['nbReserves'],
      nbNonSoldees = j['nbNonSoldees'],
      cheminLocal = j['_cheminLocal'];

  double get ratio => hauteur == 0 ? 1 : largeur / hauteur;

  String get sousTitre => [batiment, niveau].where((s) => s != null && s.isNotEmpty).join(' · ');
}

class Photo {
  /// Null tant que la photo prise hors ligne n'est pas envoyée.
  final int? id;
  final String? uuid;
  final String? url, vignetteUrl, moyenUrl;
  final bool preuveLevee;
  final DateTime? dateAjout;

  /// Fichiers sur l'appareil (mode hors ligne) : original pas encore envoyé, et vignette téléchargée.
  final String? cheminLocal, cheminVignette;

  Photo.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      uuid = j['uuid'],
      url = j['url'],
      vignetteUrl = j['vignetteUrl'],
      moyenUrl = j['moyenUrl'],
      preuveLevee = j['preuveLevee'] ?? false,
      dateAjout = _date(j['dateAjout']),
      cheminLocal = j['_cheminLocal'],
      cheminVignette = j['_cheminVignette'];

  bool get enAttenteEnvoi => id == null;
}

class Historique {
  final DateTime date;
  final Statut? statutAvant, statutApres;
  final String? auteur, commentaire;
  Historique.fromJson(Map<String, dynamic> j)
    : date = DateTime.parse(j['date']),
      statutAvant = j['statutAvant'] == null ? null : _enum(Statut.values, j['statutAvant']),
      statutApres = j['statutApres'] == null ? null : _enum(Statut.values, j['statutApres']),
      auteur = j['auteur'],
      commentaire = j['commentaire'];
}

class ReserveDetail {
  final Reserve reserve;
  final List<Photo> photos;
  final List<Historique> historique;
  ReserveDetail.fromJson(Map<String, dynamic> j)
    : reserve = Reserve.fromJson(j['reserve']),
      photos = (j['photos'] as List).map((p) => Photo.fromJson(p)).toList(),
      historique = (j['historique'] as List).map((h) => Historique.fromJson(h)).toList();
}

class ReserveInput {
  final String? uuid;
  final String description;
  final int lotId;
  final int? entrepriseId;
  final Localisation localisation;
  final Gravite gravite;
  final Phase phase;
  final DateTime? echeance;
  final int? planId;
  final double? planX, planY;
  ReserveInput({
    this.uuid,
    this.planId,
    this.planX,
    this.planY,
    required this.description,
    required this.lotId,
    this.entrepriseId,
    required this.localisation,
    required this.gravite,
    required this.phase,
    this.echeance,
  });
  Map<String, dynamic> toJson() => {
    'description': description,
    'lotId': lotId,
    'entrepriseId': entrepriseId,
    'localisation': localisation.toJson(),
    'gravite': gravite.name,
    'phase': phase.name,
    'echeance': _jour(echeance),
    'planId': planId,
    'planX': planX,
    'planY': planY,
    if (uuid != null) 'uuid': uuid,
  };
}

class LigneAvancement {
  final int? id;
  final String libelle;
  final int total, nonSoldees, enRetard, aValider, validees;
  LigneAvancement.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      libelle = j['libelle'],
      total = j['total'],
      nonSoldees = j['nonSoldees'],
      enRetard = j['enRetard'],
      aValider = j['aValider'],
      validees = j['validees'];
}

class TableauDeBord {
  final Operation operation;
  final List<LigneAvancement> parLot, parEntreprise;
  TableauDeBord.fromJson(Map<String, dynamic> j)
    : operation = Operation.fromJson(j['operation']),
      parLot = (j['parLot'] as List).map((l) => LigneAvancement.fromJson(l)).toList(),
      parEntreprise = (j['parEntreprise'] as List).map((l) => LigneAvancement.fromJson(l)).toList();
}

class Pv {
  final int id;
  final DateTime dateReception;
  final String? lotLibelle, observations;
  final int? delaiLeveeJours;
  final bool avecReserves;
  final bool avecPhotos;
  final int nbReserves;
  final String pdfUrl;
  Pv.fromJson(Map<String, dynamic> j)
    : id = j['id'],
      dateReception = DateTime.parse(j['dateReception']),
      lotLibelle = j['lotLibelle'],
      observations = j['observations'],
      delaiLeveeJours = j['delaiLeveeJours'],
      avecReserves = j['avecReserves'],
      avecPhotos = j['avecPhotos'] ?? true,
      nbReserves = j['nbReserves'],
      pdfUrl = j['pdfUrl'];
}

class FiltresReserves {
  int? lotId;
  int? entrepriseId;
  int? planId;
  Set<Statut> statuts = {};
  Phase? phase;
  bool enRetard = false;
  bool nonSoldees = false;
  String q = '';

  bool get actifs =>
      lotId != null || entrepriseId != null || statuts.isNotEmpty || phase != null || enRetard || nonSoldees;

  Map<String, dynamic> toQuery() => {
    if (lotId != null) 'lotId': '$lotId',
    if (entrepriseId != null) 'entrepriseId': '$entrepriseId',
    if (planId != null) 'planId': '$planId',
    if (statuts.isNotEmpty) 'statut': statuts.map((s) => s.name).toList(),
    if (phase != null) 'phase': phase!.name,
    if (enRetard) 'enRetard': 'true',
    if (nonSoldees) 'nonSoldees': 'true',
    if (q.isNotEmpty) 'q': q,
  };
}

String formatJour(DateTime? d) =>
    d == null ? '-' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

String jourIso(DateTime d) => _jour(d)!;
