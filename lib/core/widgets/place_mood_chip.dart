import 'package:flutter/material.dart';
import '../services/places_service.dart';

class PlaceMoodChip extends StatelessWidget {
  final PlaceMood mood;
  final bool large;

  const PlaceMoodChip({super.key, required this.mood, this.large = false});

  @override
  Widget build(BuildContext context) {
    if (mood == PlaceMood.quiet) return const SizedBox.shrink();

    final color = mood.color;
    final fontSize = large ? 13.0 : 11.0;
    final vPad = large ? 6.0 : 4.0;
    final hPad = large ? 12.0 : 8.0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(mood.emoji, style: TextStyle(fontSize: fontSize)),
          const SizedBox(width: 4),
          Text(
            mood.label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
