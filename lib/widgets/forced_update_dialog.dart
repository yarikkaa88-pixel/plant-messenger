import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';

/// Блокирующее окно обязательного обновления: закрыть его нельзя, пока
/// установленная версия ниже минимальной из админ-панели.
class ForcedUpdateDialog extends StatelessWidget {
  const ForcedUpdateDialog({
    super.key,
    required this.version,
    required this.onRetry,
    required this.onDownload,
  });

  /// Версия, до которой нужно обновиться.
  final String version;
  final VoidCallback onRetry;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: PlantColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Нужно обновить PLANT', style: PlantText.title(size: 19)),
        content: Text(
          'Доступна версия $version. Без обновления приложение работать не будет.',
          style: PlantText.body(size: 14.5, color: PlantColors.inkSoft),
        ),
        actions: [
          TextButton(
            onPressed: onRetry,
            child: Text('Проверить снова', style: PlantText.caption(size: 13.5)),
          ),
          FilledButton(
            onPressed: onDownload,
            style: FilledButton.styleFrom(backgroundColor: PlantColors.brand),
            child: Text('Скачать', style: PlantText.button(size: 14.5)),
          ),
        ],
      ),
    );
  }
}
