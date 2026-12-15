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
      themeMode: ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 220),
      home: isLoggedIn ? const HomeScreen() : const WelcomeScreen(),
      builder: (context, child) {
        final width = MediaQuery.sizeOf(context).width;
        if (width <= 560) return child!;
        // На широком экране держим «телефонную» колонку по центру.
        return ColoredBox(
          color: const Color(0xFFEDF2EF),
          child: Center(
            child: Container(
              width: 460,
              clipBehavior: Clip.antiAlias,
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x1A0E1F17),
                    blurRadius: 40,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
