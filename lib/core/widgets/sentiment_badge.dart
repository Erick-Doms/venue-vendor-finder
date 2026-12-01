import 'package:flutter/material.dart';

class SentimentBadge extends StatelessWidget {
  final String sentiment; // positive | neutral | negative
  final double? confidence;

  const SentimentBadge({super.key, required this.sentiment, this.confidence});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = _style(sentiment);
    final pct = confidence == null ? '' : " ${(confidence! * 100).toStringAsFixed(0)}%";

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            "${_capitalize(sentiment)}$pct",
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  (Color, IconData) _style(String s) {
    switch (s) {
      case 'positive':
        return (const Color(0xFF2E7D32), Icons.sentiment_satisfied_alt);
      case 'negative':
        return (const Color(0xFFC62828), Icons.sentiment_dissatisfied);
      default:
        return (const Color(0xFF607D8B), Icons.sentiment_neutral);
    }
  }

  String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
