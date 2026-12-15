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
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => screen),
    );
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
                const Spacer(flex: 3),
                FadeSlideIn(
                  child: const PlantLogo(size: 84),
                ),
                const SizedBox(height: 22),
                FadeSlideIn(
                  index: 1,
                  child: Column(
                    children: [
                      const PlantTitle(fontSize: 32),
                      const SizedBox(height: 10),
                      PlantSubtitle(
                        text: 'Тихий мессенджер для своих.\n'
                            'Переписка, каналы и звонки',
                      ),
                    ],
                  ),
                ),
                const Spacer(flex: 2),
                const FadeSlideIn(index: 2, child: _PreviewCard()),
                const Spacer(flex: 3),
                FadeSlideIn(
                  index: 3,
                  child: PlantButton(
                    label: 'Войти',
                    onPressed: () => _open(context, const LoginScreen()),
                  ),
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
                const SizedBox(height: 18),
                Text(
                  'PLANT · 2026',
                  style: PlantText.micro(color: PlantColors.inkMuted),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Небольшая «витрина»: два пузыря переписки, чтобы экран не был пустым.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: PlantColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: PlantColors.hairline),
        boxShadow: PlantColors.shadowCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: PlantColors.brandGradient,
                ),
                child: const Icon(
                  Icons.spa_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Text('PLANT', style: PlantText.title(size: 14)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: PlantColors.brandWash,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'онлайн',
                  style: PlantText.micro(
                    size: 10,
                    color: PlantColors.brandDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _PreviewBubble(
            text: 'Привет! Теперь мы тут 🌿',
            mine: false,
          ),
          const SizedBox(height: 7),
          const _PreviewBubble(
            text: 'Уже вижу. Мне нравится',
            mine: true,
          ),
        ],
      ),
    );
  }
}

class _PreviewBubble extends StatelessWidget {
  const _PreviewBubble({required this.text, required this.mine});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: mine ? PlantColors.bubbleSentGradient : null,
          color: mine ? null : PlantColors.surfaceMuted,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(15),
            topRight: const Radius.circular(15),
            bottomLeft: Radius.circular(mine ? 15 : 5),
            bottomRight: Radius.circular(mine ? 5 : 15),
          ),
        ),
        child: Text(text, style: PlantText.body(size: 13.5)),
      ),
    );
  }
}
