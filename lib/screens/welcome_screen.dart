import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_title.dart';
import 'login_screen.dart';
import 'register_screen.dart';

/// Первый экран: знак, короткое обещание и два действия.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PlantBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const Spacer(flex: 4),
                FadeSlideIn(child: const PlantLogo(size: 76)),
                const SizedBox(height: 20),
                FadeSlideIn(
                  index: 1,
                  child: Column(
                    children: [
                      const PlantTitle(fontSize: 32),
                      const SizedBox(height: 10),
                      PlantSubtitle(
                        text:
                            'Тихий мессенджер для своих.\n'
                            'Переписка, каналы и звонки',
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 5),
                FadeSlideIn(
                  index: 3,
                  child: PlantButton(label: 'Войти', onPressed: () => _open(context, const LoginScreen())),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  index: 4,
                  child: PlantButton(
                    label: 'Создать аккаунт',
                    variant: PlantButtonVariant.glass,
                    onPressed: () => _open(context, const RegisterScreen()),
                  ),
                ),
                const SizedBox(height: 16),
                Text('PLANT · 2026', style: PlantText.micro(color: PlantColors.inkMuted)),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
