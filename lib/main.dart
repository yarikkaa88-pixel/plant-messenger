import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import 'app_navigator.dart';
import 'screens/banned_screen.dart';
import 'screens/home_screen.dart';
import 'screens/maintenance_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/app_config_service.dart';
import 'services/auth_service.dart';
import 'services/call_service.dart';
import 'services/notification_service.dart';
import 'services/plant_data_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // На вебе дерево семантики включаем сразу: без него скринридеры и
  // автотесты видят только canvas без кнопок и полей.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
  await PlantDataService.init();
  await AuthService.init();
  // Настройки админ-панели нужны до первого кадра: от них зависит, показывать
  // ли экран обслуживания.
  await AppConfigService.instance.load();
  AppConfigService.instance.startAutoRefresh();
  // Firebase/уведомления поднимаем после сессии: если пользователь уже вошёл,
  // сразу привязываем FCM-токен к его аккаунту.
  await NotificationService.instance.init();
  // Уведомления о сообщениях из сокета: работают и без Firebase, пока
  // приложение запущено.
  NotificationService.instance.attachRealtime();
  // Звонки слушают сокет с самого старта: входящий вызов должен открываться
  // на любом экране, а не только внутри чата.
  CallService.instance.initialize();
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

/// Показывает экран бана, экран обслуживания или обычный старт.
class _AppGate extends StatelessWidget {
  const _AppGate({required this.onLeaveBanned});

  final VoidCallback onLeaveBanned;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppConfigService.instance, PlantDataService.instance]),
      builder: (context, _) {
        final config = AppConfigService.instance.config;
        final bannedReason = PlantDataService.instance.bannedReason;
        if (bannedReason != null) {
          return BannedScreen(reason: bannedReason, onLeave: onLeaveBanned);
        }
        if (config.maintenance) {
          return MaintenanceScreen(message: config.maintenanceMessage);
        }
        final loggedIn = PlantDataService.instance.currentUser != null;
        return loggedIn ? const HomeScreen() : const WelcomeScreen();
      },
    );
  }
}

class _PlantAppState extends State<PlantApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppConfigService.instance.addListener(_onAppStateChanged);
    PlantDataService.instance.addListener(_onAppStateChanged);
  }

  @override
  void dispose() {
    AppConfigService.instance.removeListener(_onAppStateChanged);
    PlantDataService.instance.removeListener(_onAppStateChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Обслуживание или бан должны накрыть приложение целиком, даже если
  /// человек уже сидит в чате: иначе экран остаётся поверх «ворот».
  void _onAppStateChanged() {
    final blocked =
        AppConfigService.instance.config.maintenance || PlantDataService.instance.bannedReason != null;
    if (!blocked) return;
    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  void _leaveBanned() {
    PlantDataService.instance.clearBanReason();
    appNavigatorKey.currentState?.popUntil((route) => route.isFirst);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // В фоне системное уведомление показывает сама FCM — локальное дублировать не надо.
    NotificationService.instance
        .setForeground(state == AppLifecycleState.resumed);
    // Возвращаясь в приложение, перечитываем флаги админ-панели: обслуживание,
    // обязательное обновление и уведомление могли поменяться.
    if (state == AppLifecycleState.resumed) {
      AppConfigService.instance.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'PLANT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      themeAnimationDuration: const Duration(milliseconds: 220),
      home: _AppGate(onLeaveBanned: _leaveBanned),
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
