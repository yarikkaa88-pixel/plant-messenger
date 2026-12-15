import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Карточка ошибки авторизации в стиле Telegram.
class AuthErrorText extends StatelessWidget {
  const AuthErrorText({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: PlantColors.danger.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: PlantColors.danger,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                message,
                style: PlantText.body(
                  size: 14,
                  color: PlantColors.danger,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

