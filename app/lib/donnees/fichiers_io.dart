import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

ImageProvider? imageFichier(String? chemin) {
  if (chemin == null) return null;
  final f = File(chemin);
  return f.existsSync() ? FileImage(f) : null;
}

Future<void> ecrireFichier(String chemin, Uint8List octets) async {
  final f = File(chemin);
  await f.parent.create(recursive: true);
  await f.writeAsBytes(octets, flush: true);
}

Future<Uint8List?> lireFichier(String chemin) async {
  final f = File(chemin);
  return await f.exists() ? f.readAsBytes() : null;
}

Future<void> supprimerFichier(String? chemin) async {
  if (chemin == null) return;
  final f = File(chemin);
  if (await f.exists()) await f.delete();
}
