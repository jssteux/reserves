import 'package:flutter/material.dart';

import 'api.dart';
import 'donnees/fichiers.dart';
import 'models.dart';

/// Image d'une photo : fichier local si disponible (hors ligne), sinon téléchargée.
ImageProvider? imagePhoto(Photo p, {bool vignette = false}) {
  final locale = imageFichier(p.cheminLocal) ?? (vignette ? imageFichier(p.cheminVignette) : null);
  if (locale != null) return locale;
  final url = vignette ? (p.vignetteUrl ?? p.url) : (p.moyenUrl ?? p.url);
  return url == null ? imageFichier(p.cheminVignette) : NetworkImage(Api.instance.url(url));
}

/// Image d'un plan : fichier local si disponible, sinon téléchargée.
ImageProvider imagePlan(Plan p) => imageFichier(p.cheminLocal) ?? NetworkImage(Api.instance.url(p.imageUrl));

/// Affiche une photo ; hors ligne, retombe sur la vignette enregistrée si la grande taille n'est pas disponible.
class PhotoImage extends StatelessWidget {
  final Photo photo;
  final bool vignette;
  final BoxFit? fit;
  final double? width, height;
  const PhotoImage(this.photo, {super.key, this.vignette = false, this.fit, this.width, this.height});

  @override
  Widget build(BuildContext context) {
    final principale = imagePhoto(photo, vignette: vignette);
    final repli = imageFichier(photo.cheminVignette);
    Widget absente() => SizedBox(width: width, height: height, child: const Icon(Icons.image_not_supported));
    if (principale == null) return absente();
    return Image(
      image: principale,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, _, _) =>
          repli == null ? absente() : Image(image: repli, fit: fit, width: width, height: height),
    );
  }
}
