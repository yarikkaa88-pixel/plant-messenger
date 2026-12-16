import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';

/// Экран для забаненного аккаунта: показывает причину и закрывает доступ,
/// пока администратор не снимет блокировку.
class BannedScreen extends StatelessWidget {
  const BannedScreen({super.key, required this.reason, required this.onLeave});

  final String reason;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlantColors.chatBg,
      body: PlantBackground(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: PlantColors.danger.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.block_rounded, size: 46, color: PlantColors.danger),
                  ),
                  const SizedBox(height: 22),
                  Text('Аккаунт заблокирован', style: PlantText.title(size: 22), textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  Text(
                    'Администратор закрыл доступ к PLANT для этого аккаунта.',
                    style: PlantText.body(size: 15, color: PlantColors.muted),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: PlantColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PlantColors.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Причина', style: PlantText.micro(size: 11, color: PlantColors.forest)),
                        const SizedBox(height: 6),
                        Text(reason, style: PlantText.body(size: 15)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  PlantButton(label: 'ПОНЯТНО', icon: Icons.arrow_forward_rounded, onPressed: onLeave),
                  const SizedBox(height: 12),
                  Text(
                    'Если это ошибка — напишите администратору.',
                    style: GoogleFonts.nunito(fontSize: 13, color: PlantColors.muted),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
