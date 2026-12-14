import 'package:flutter/material.dart';

import '../models.dart';
import '../plan_view.dart';

/// Choix de la position d'une réserve sur un plan. Renvoie la position relative (0 à 1).
class PlanPickerScreen extends StatefulWidget {
  final Plan plan;
  final Offset? position;
  final List<Reserve> autresReserves;
  const PlanPickerScreen({super.key, required this.plan, this.position, this.autresReserves = const []});

  @override
  State<PlanPickerScreen> createState() => _PlanPickerScreenState();
}

class _PlanPickerScreenState extends State<PlanPickerScreen> {
  late Offset? _position = widget.position;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.plan.nom)),
    body: Column(
      children: [
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text('Touchez le plan à l\'endroit du désordre. Pincez pour zoomer.'),
        ),
        Expanded(
          child: ColoredBox(
            color: Colors.grey.shade200,
            child: PlanAvecEpingles(
              plan: widget.plan,
              reserves: widget.autresReserves,
              position: _position,
              onTapPlan: (p) => setState(() => _position = p),
            ),
          ),
        ),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(
          onPressed: _position == null ? null : () => Navigator.pop(context, _position),
          icon: const Icon(Icons.check),
          label: const Text('Valider la position'),
        ),
      ),
    ),
  );
}
