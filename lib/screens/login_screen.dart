import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import '../widgets/auth_error_text.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_glass.dart';
import '../widgets/plant_input.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _tagController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _errorMessage;
  bool _loading = false;

  @override
  void dispose() {
    _tagController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final result = await AuthService.instance.login(
      tag: _tagController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    switch (result) {
      case LoginResult.success:
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      case LoginResult.emptyFields:
        setState(() => _errorMessage = 'Введите логин и пароль');
      case LoginResult.userNotFound:
        setState(() => _errorMessage = 'Неверный логин или аккаунт не найден');
      case LoginResult.wrongPassword:
        setState(() => _errorMessage = 'Неверный пароль');
      case LoginResult.banned:
        setState(
          () => _errorMessage = AuthService.instance.lastBanReason ?? 'Аккаунт заблокирован администратором',
        );
      case LoginResult.networkError:
        setState(() => _errorMessage = 'Нет подключения к серверу');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlantColors.chatBg,
      body: PlantBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  color: PlantColors.ink,
                  style: IconButton.styleFrom(
                    backgroundColor: PlantColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: PlantColors.hairline),
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                FadeSlideIn(
                  child: Text(
                    'С возвращением',
                    style: PlantText.display(size: 26),
                  ),
                ),
                const SizedBox(height: 8),
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    'Введите тег и пароль, чтобы продолжить переписку',
                    style: PlantText.body(
                      size: 14.5,
                      color: PlantColors.inkSoft,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                FadeSlideIn(
                  index: 2,
                  child: PlantGlass(
                    radius: 24,
                    shadows: PlantColors.shadowCard,
                    borderColor: PlantColors.hairline,
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        PlantInput(
                          hint: 'Тег',
                          icon: Icons.alternate_email_rounded,
                          controller: _tagController,
                        ),
                        const SizedBox(height: 12),
                        PlantInput(
                          hint: 'Пароль',
                          icon: Icons.lock_outline_rounded,
                          obscureText: true,
                          controller: _passwordController,
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          AuthErrorText(message: _errorMessage!),
                        ],
                        const SizedBox(height: 18),
                        PlantButton(
                          label: 'Войти',
                          loading: _loading,
                          onPressed: _loading ? () {} : _submit,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
