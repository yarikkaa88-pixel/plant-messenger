import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';

/// Подтверждение удаления аккаунта. Действие необратимое, поэтому в диалоге
/// прямо перечислено, что исчезнет: человек должен понимать, что теряет.
Future<bool> confirmDeleteAccount(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Удалить аккаунт?'),
      content: const Text(
        'Аккаунт, сообщения, личные чаты, каналы и подписки удалятся навсегда. '
        'Восстановить их не получится.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Отмена')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: PlantColors.danger),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Удалить'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
