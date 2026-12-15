import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/plant_colors.dart';
import '../widgets/auth_error_text.dart';
import '../widgets/plant_background.dart';
import '../widgets/plant_button.dart';
import '../widgets/plant_input.dart';
import '../widgets/plant_title.dart';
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
      case RegisterResult.phoneTaken:
        setState(() => _errorMessage = 'Этот номер уже зарегистрирован');
      case RegisterResult.networkError:
        setState(
          () => _errorMessage =
              'Не удалось подключиться к серверу',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PlantBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new),
                    color: PlantColors.darkGreen,
                  ),
                ),
                const SizedBox(height: 16),
                const PlantTitle(),
                const SizedBox(height: 20),
                const PlantSubtitle(
                  text:
                      'Придумайте свой логин и пароль\nи введите номер телефона',
                ),
                const SizedBox(height: 32),
                PlantInput(hint: 'ИМЯ', controller: _nameController),
                const SizedBox(height: 14),
                PlantInput(hint: 'ТЕГ (a-z, 0-9)', controller: _tagController),
                const SizedBox(height: 14),
                PlantInput(
                  hint: 'ПАРОЛЬ',
                  obscureText: true,
                  controller: _passwordController,
                ),
                const SizedBox(height: 14),
                PlantInput(
                  hint: 'НОМЕР ТЕЛЕФОНА',
                  keyboardType: TextInputType.phone,
                  controller: _phoneController,
                ),
                const Spacer(),
                if (_errorMessage != null) AuthErrorText(message: _errorMessage!),
                PlantButton(
                  label: _loading ? 'РЕГИСТРАЦИЯ...' : 'РЕГИСТРАЦИЯ',
                  onPressed: _loading ? () {} : _submit,
                ),
                const SizedBox(height: 64),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
