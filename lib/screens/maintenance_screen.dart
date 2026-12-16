import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/app_config_service.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import '../widgets/plant_title.dart';

/// Экран «идут работы»: показывается, когда админ отключил приложение.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, required this.message});

  final String message;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  bool _checking = false;

  Future<void> _retry() async {
    setState(() => _checking = true);
    // Когда сервер снимет режим, слушатель в main.dart пересоберёт приложение.
    await AppConfigService.instance.load();
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlantColors.chatBg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: PlantColors.brandWash, shape: BoxShape.circle),
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: CustomPaint(painter: PlanetMarkPainter(sphere: PlantColors.brand, ring: PlantColors.brandBright)),
                ),
              ),
              const SizedBox(height: 20),
              Text('PLANT отдыхает', style: PlantText.title(size: 22), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                widget.message,
                style: PlantText.body(size: 15, color: PlantColors.inkSoft),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _checking ? null : _retry,
                  style: FilledButton.styleFrom(
                    backgroundColor: PlantColors.brand,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(_checking ? 'Проверяем…' : 'Попробовать снова', style: PlantText.button(size: 15)),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => launchUrl(Uri.parse(AppConfigService.instance.downloadUrl)),
                child: Text('Открыть сайт PLANT', style: PlantText.caption(size: 13.5)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
