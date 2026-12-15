import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/plant_data_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PlantDataService.init();
  await AuthService.init();
  // Firebase/уведомления поднимаем после сессии: если пользователь уже вошёл,
  // сразу привязываем FCM-токен к его аккаунту.
  await NotificationService.instance.init();
  if (PlantDataService.instance.currentUser != null) {
    await NotificationService.instance.registerToken();
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const PlantApp());
}

class PlantApp extends StatefulWidget {
  const PlantApp({super.key});

  @override
  State<PlantApp> createState() => _PlantAppState();
}

class _PlantAppState extends State<PlantApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // В фоне системное уведомление показывает сама FCM — локальное дублировать не надо.
    NotificationService.instance
        .setForeground(state == AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = PlantDataService.instance.currentUser != null;

    return MaterialApp(
      title: 'PLANT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      darkTheme: AppTheme.darkTheme,
      home: isLoggedIn ? const HomeScreen() : const WelcomeScreen(),
    );
  }
}
