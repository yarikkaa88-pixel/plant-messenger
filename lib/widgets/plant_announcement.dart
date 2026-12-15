import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Общее уведомление из админ-панели: тонкая полоса над списком чатов.
class PlantAnnouncement extends StatelessWidget {
  const PlantAnnouncement({super.key, required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: PlantColors.brandWash,
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.campaign_rounded, size: 18, color: PlantColors.brandDeep),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: PlantText.body(size: 13.5, color: PlantColors.brandDeep, weight: FontWeight.w700),
            ),
          ),
          IconButton(
            onPressed: onClose,
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: const Icon(Icons.close_rounded, size: 17, color: PlantColors.brandDeep),
            tooltip: 'Скрыть',
          ),
        ],
      ),
    );
  }
}
