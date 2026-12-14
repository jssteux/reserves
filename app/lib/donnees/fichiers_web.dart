import 'dart:typed_data';

import 'package:flutter/widgets.dart';

ImageProvider? imageFichier(String? chemin) => null;

Future<void> ecrireFichier(String chemin, Uint8List octets) async =>
    throw UnsupportedError('Pas de fichiers locaux sur le Web');

Future<Uint8List?> lireFichier(String chemin) async => null;

Future<void> supprimerFichier(String? chemin) async {}
