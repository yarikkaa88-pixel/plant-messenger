import 'package:flutter/material.dart';

import '../config/user_limits.dart';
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

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _tagController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _errorMessage;
  bool _loading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _tagController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_tagController.text.trim().length < kTagMinLength) {
      setState(() => _errorMessage = 'Тег: от 3 до 10 символов');
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    final result = await AuthService.instance.register(
      name: _nameController.text,
      tag: _tagController.text,
      password: _passwordController.text,
      phone: _phoneController.text,
    );

    if (!mounted) return;
    setState(() => _loading = false);

    switch (result) {
      case RegisterResult.success:
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      case RegisterResult.emptyFields:
        setState(() => _errorMessage = 'Заполните все поля');
      case RegisterResult.nicknameTaken:
        setState(() => _errorMessage = 'Этот ник уже занят');
      case RegisterResult.tagTaken:
        setState(() => _errorMessage = 'Этот тег уже занят');
      case RegisterResult.invalidTag:
        setState(() => _errorMessage = 'Тег: только строчные английские буквы и цифры');
      case RegisterResult.nicknameTooLong:
        setState(() => _errorMessage = 'Имя: не больше 40 символов');
      case RegisterResult.tagLength:
        setState(() => _errorMessage = 'Тег: от 3 до 10 символов');
      case RegisterResult.phoneTaken:
        setState(() => _errorMessage = 'Этот номер уже зарегистрирован');
      case RegisterResult.networkError:
        setState(() => _errorMessage = 'Не удалось подключиться к серверу');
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
                FadeSlideIn(child: Text('Создать аккаунт', style: PlantText.display(size: 26))),
                const SizedBox(height: 8),
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    'Имя, тег и пароль — остальное можно позже',
                    style: PlantText.body(size: 14.5, color: PlantColors.inkSoft),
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
                          hint: 'Имя (до 40 символов)',
                          icon: Icons.person_outline_rounded,
                          controller: _nameController,
                          maxLength: kNicknameMaxLength,
                        ),
                        const SizedBox(height: 12),
                        PlantInput(
                          hint: 'Тег (a-z, 0-9, 3–10)',
                          icon: Icons.alternate_email_rounded,
                          controller: _tagController,
                          maxLength: kTagMaxLength,
                        ),
                        const SizedBox(height: 12),
                        PlantInput(
                          hint: 'Пароль',
                          icon: Icons.lock_outline_rounded,
                          obscureText: true,
                          controller: _passwordController,
                        ),
                        const SizedBox(height: 12),
                        PlantInput(
                          hint: 'Номер телефона',
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          controller: _phoneController,
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 12),
                          AuthErrorText(message: _errorMessage!),
                        ],
                        const SizedBox(height: 18),
                        PlantButton(
                          label: 'Зарегистрироваться',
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
