import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/plant_message.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import 'plant_glass.dart';

/// Пузырь сообщения в стиле Telegram: светло-зелёный для исходящих,
/// белый для входящих, «хвостик» и компактная строка статуса.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    this.onDelete,
    this.onEdit,
  });

  final PlantMessage message;
  final bool isMine;
  final VoidCallback? onDelete;
  final ValueChanged<String>? onEdit;

  void _showMenu(BuildContext context) {
    showPlantSheet<void>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message.type == MessageType.text && onEdit != null)
            PlantSheetAction(
              icon: Icons.edit_rounded,
              label: 'Изменить',
              subtitle: 'Отредактировать текст',
              onTap: () {
                Navigator.of(context).pop();
                onEdit!.call(message.content);
              },
            ),
          if (onDelete != null)
            PlantSheetAction(
              icon: Icons.delete_outline_rounded,
              label: 'Удалить',
              subtitle: 'Убрать сообщение у всех',
              danger: true,
              onTap: () {
                Navigator.of(context).pop();
                onDelete!.call();
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: isMine ? () => _showMenu(context) : null,
      child: Align(
        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 5),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.78,
          ),
          padding: const EdgeInsets.fromLTRB(11, 7, 11, 5),
          decoration: BoxDecoration(
            color: isMine ? PlantColors.bubbleSent : PlantColors.bubbleReceived,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(12),
              topRight: const Radius.circular(12),
              bottomLeft: Radius.circular(isMine ? 12 : 2),
              bottomRight: Radius.circular(isMine ? 2 : 12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MessageContent(message: message, isMine: isMine),
              const SizedBox(height: 3),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    _formatTime(message.sentAt),
                    style: PlantText.micro(
                      size: 11.5,
                      color: isMine
                          ? PlantColors.accentDeep.withValues(alpha: 0.85)
                          : PlantColors.muted,
                    ),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 3),
                    const Icon(
                      Icons.done_all_rounded,
                      size: 14,
                      color: PlantColors.readTick,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

/// Содержимое сообщения в зависимости от типа.
class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message, required this.isMine});

  final PlantMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final textColor = PlantColors.darkGreen;

    return switch (message.type) {
      MessageType.text => Text(
          message.content,
          style: PlantText.body(
            size: 15,
            color: textColor,
            weight: FontWeight.w400,
            height: 1.3,
          ),
        ),
      MessageType.photo => _PhotoContent(path: message.content),
      MessageType.videoCircle => VideoCircleBubble(path: message.content),
      MessageType.file => _FileContent(
          fileName: message.fileName ?? 'Файл',
          fileUrl: message.content,
          isMine: isMine,
        ),
    };
  }
}

class _PhotoContent extends StatelessWidget {
  const _PhotoContent({required this.path});

  final String path;

  bool get _isNetwork =>
      path.startsWith('http://') || path.startsWith('https://');
  bool get _isDataUrl => path.startsWith('data:');

  void _openImage(BuildContext context) {
    final provider = _makeProvider();
    if (provider == null) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: InteractiveViewer(
            child: Image(image: provider, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  ImageProvider? _makeProvider() {
    if (_isDataUrl) {
      final comma = path.indexOf(',');
      if (comma == -1) return null;
      final bytes = base64Decode(path.substring(comma + 1));
      return MemoryImage(bytes);
    }
    if (_isNetwork) return NetworkImage(path);
    final file = File(path);
    if (file.existsSync()) return FileImage(file);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final provider = _makeProvider();
    if (provider == null) {
      return Text('📷 Фото', style: PlantText.body(size: 14));
    }
    return GestureDetector(
      onTap: () => _openImage(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image(
          image: provider,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// Видеокружок: круглый превью-элемент с бликом.
class VideoCircleBubble extends StatelessWidget {
  const VideoCircleBubble({super.key, required this.path});

  final String path;

  Future<void> _openVideo() async {
    if (path.startsWith('data:')) {
      final comma = path.indexOf(',');
      if (comma == -1) return;
      final bytes = base64Decode(path.substring(comma + 1));
      final tempDir = Directory.systemTemp;
      final tempFile = File(
        '${tempDir.path}/video_${DateTime.now().millisecondsSinceEpoch}.mp4',
      );
      await tempFile.writeAsBytes(bytes);
      final uri = Uri.file(tempFile.path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } else {
      final uri = Uri.parse(path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openVideo,
      child: Container(
        width: 138,
        height: 138,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: PlantColors.accentDeep,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.play_circle_fill_rounded,
              size: 54,
              color: Colors.white.withValues(alpha: 0.92),
            ),
            Positioned(
              bottom: 14,
              child: Text(
                'видеокружок',
                style: PlantText.micro(
                  size: 10,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileContent extends StatelessWidget {
  const _FileContent({
    required this.fileName,
    required this.fileUrl,
    required this.isMine,
  });

  final String fileName;
  final String fileUrl;
  final bool isMine;

  Future<void> _openFile() async {
    final uri = Uri.parse(fileUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tint = PlantColors.accentDeep;
    return GestureDetector(
      onTap: _openFile,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: PlantColors.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.insert_drive_file_rounded, color: tint, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                fileName,
                style: PlantText.body(size: 14, color: tint),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.open_in_new_rounded, size: 15, color: tint),
          ],
        ),
      ),
    );
  }
}


