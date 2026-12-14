import 'package:flutter/material.dart';

import 'images.dart';
import 'models.dart';
import 'widgets.dart';

/// Affiche un plan avec les réserves positionnées dessus (épingles colorées par statut).
///
/// - [onTapPlan] reçoit la position relative (0 à 1) d'un appui sur une zone libre du plan.
/// - [onTapReserve] est appelé à l'appui sur une épingle.
/// - [position] affiche une épingle « en cours de placement ».
class PlanAvecEpingles extends StatefulWidget {
  final Plan plan;
  final List<Reserve> reserves;
  final Offset? position;
  final int? reserveMiseEnAvant;
  final void Function(Offset position)? onTapPlan;
  final void Function(Reserve reserve)? onTapReserve;
  final bool zoomable;

  const PlanAvecEpingles({
    super.key,
    required this.plan,
    this.reserves = const [],
    this.position,
    this.reserveMiseEnAvant,
    this.onTapPlan,
    this.onTapReserve,
    this.zoomable = true,
  });

  @override
  State<PlanAvecEpingles> createState() => _PlanAvecEpinglesState();
}

class _PlanAvecEpinglesState extends State<PlanAvecEpingles> {
  final _transformation = TransformationController();
  double _zoom = 1;

  @override
  void initState() {
    super.initState();
    // Les épingles gardent la même taille à l'écran quel que soit le zoom.
    _transformation.addListener(() {
      final z = _transformation.value.getMaxScaleOnAxis();
      if ((z - _zoom).abs() > 0.01) setState(() => _zoom = z);
    });
  }

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plan = AspectRatio(
      aspectRatio: widget.plan.ratio,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: widget.onTapPlan == null
                      ? null
                      : (d) => widget.onTapPlan!(
                          Offset((d.localPosition.dx / w).clamp(0, 1), (d.localPosition.dy / h).clamp(0, 1)),
                        ),
                  child: Image(
                    image: imagePlan(widget.plan),
                    fit: BoxFit.fill,
                    errorBuilder: (_, e, _) => const Center(child: Icon(Icons.broken_image, size: 48)),
                  ),
                ),
              ),
              for (final r in widget.reserves.where((r) => r.estPlacee))
                _epingle(
                  r.planX! * w,
                  r.planY! * h,
                  couleurStatut(r.statut),
                  r.numero > 0 ? '${r.numero}' : '•',
                  miseEnAvant: r.id == widget.reserveMiseEnAvant,
                  onTap: widget.onTapReserve == null ? null : () => widget.onTapReserve!(r),
                ),
              if (widget.position != null)
                _epingle(
                  widget.position!.dx * w,
                  widget.position!.dy * h,
                  Theme.of(context).colorScheme.primary,
                  '+',
                  miseEnAvant: true,
                ),
            ],
          );
        },
      ),
    );
    if (!widget.zoomable) return plan;
    return InteractiveViewer(
      transformationController: _transformation,
      minScale: 1,
      maxScale: 6,
      child: Center(child: plan),
    );
  }

  Widget _epingle(double x, double y, Color couleur, String texte, {bool miseEnAvant = false, VoidCallback? onTap}) {
    final taille = (miseEnAvant ? 34.0 : 26.0) / _zoom;
    return Positioned(
      left: x - taille / 2,
      top: y - taille / 2,
      width: taille,
      height: taille,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: couleur,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2 / _zoom),
            boxShadow: [BoxShadow(color: Colors.black38, blurRadius: 4 / _zoom)],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            child: Padding(
              padding: EdgeInsets.all(3 / _zoom),
              child: Text(
                texte,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Légende des couleurs de statut.
class LegendeStatuts extends StatelessWidget {
  const LegendeStatuts({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      for (final s in Statut.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 6, backgroundColor: couleurStatut(s)),
            const SizedBox(width: 4),
            Text(s.libelle, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
    ],
  );
}
