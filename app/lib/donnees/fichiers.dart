// Accès aux fichiers de l'appareil : implémentation réelle sur mobile et bureau, vide sur le Web.
export 'fichiers_web.dart' if (dart.library.io) 'fichiers_io.dart';
