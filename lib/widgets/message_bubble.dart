import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/plant_message.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import 'plant_glass.dart';

/// Пузырь сообщения.
///
/// Исходящие — мягкая зелень без рамки, входящие — белая карточка.
/// Угол со стороны автора срезан: он и заменяет «хвостик».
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
    const radius = Radius.circular(18);
    const tail = Radius.circular(6);

    return FadeSlideIn(
      index: 0,
      offset: const Offset(0, 0.2),
      duration: const Duration(milliseconds: 190),
      child: GestureDetector(
        onLongPress: isMine ? () => _showMenu(context) : null,
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: EdgeInsets.only(
              bottom: 6,
              left: isMine ? 42 : 0,
              right: isMine ? 0 : 42,
            ),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76,
            ),
            padding: const EdgeInsets.fromLTRB(13, 8, 12, 7),
            decoration: BoxDecoration(
              gradient: isMine ? PlantColors.bubbleSentGradient : null,
              color: isMine ? null : PlantColors.bubbleReceived,
              borderRadius: BorderRadius.only(
                topLeft: radius,
                topRight: radius,
                bottomLeft: isMine ? radius : tail,
                bottomRight: isMine ? tail : radius,
              ),
              border: isMine
                  ? null
                  : Border.all(color: PlantColors.hairline),
              boxShadow: PlantColors.shadowSoft,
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
                        size: 11,
                        color: isMine
                            ? PlantColors.brandDeep.withValues(alpha: 0.7)
                            : PlantColors.inkMuted,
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
      ),
    );
  }

  String _formatTime(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
}

/// Содержимое сообщения в зависимости от типа.
class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message, required this.isMine});

  final PlantMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return switch (message.type) {
      MessageType.text => Text(
          message.content,
          style: PlantText.body(
            size: 15,
            color: PlantColors.ink,
            height: 1.35,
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
      barrierColor: const Color(0xD90E1F17),
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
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
        borderRadius: BorderRadius.circular(12),
        child: Image(
          image: provider,
          width: double.infinity,
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// Видеокружок.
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
        width: 136,
        height: 136,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: PlantColors.brandGradient,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.play_arrow_rounded,
              size: 46,
              color: Colors.white.withValues(alpha: 0.95),
            ),
            Positioned(
              bottom: 16,
              child: Text(
                'видеокружок',
                style: PlantText.micro(
                  size: 10,
                  color: Colors.white.withValues(alpha: 0.85),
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
    const tint = PlantColors.brandDeep;
    return GestureDetector(
      onTap: _openFile,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: PlantColors.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.insert_drive_file_rounded, color: tint, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                fileName,
                style: PlantText.body(size: 14, color: tint),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.open_in_new_rounded, size: 15, color: tint),
          ],
        ),
      ),
    );
  }
}
