import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Звание рядом с ником: выдаётся из админ-панели.
class PlantRankChip extends StatelessWidget {
  const PlantRankChip(this.rank, {super.key, this.compact = false});

  final String rank;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 1 : 2),
      decoration: BoxDecoration(
        color: PlantColors.brandWash,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        rank,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PlantText.micro(size: compact ? 10 : 11, color: PlantColors.brandDeep),
      ),
    );
  }
}
