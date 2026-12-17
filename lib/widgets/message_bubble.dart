import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/plant_message.dart';
import '../services/media_url.dart';
import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import 'plant_avatar.dart';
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
    this.showAuthor = false,
    this.onDelete,
    this.onEdit,
    this.animateIn = false,
  });

  final PlantMessage message;
  final bool isMine;

  /// Подписывать входящие именем автора — нужно только в группах: в личной
  /// переписке подписывать нечего, собеседник и так один.
  final bool showAuthor;

  /// Появление со сдвигом — только для свежего сообщения. Иначе пузыри
  /// мигали бы каждый раз, когда список пересобирается или прокручивается.
  final bool animateIn;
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
    const radius = Radius.circular(12);

    final bubble = GestureDetector(
        onLongPress: isMine ? () => _showMenu(context) : null,
        child: Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: EdgeInsets.only(bottom: 3, left: isMine ? 48 : 0, right: isMine ? 0 : 48),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76 > 520 ? 520 : MediaQuery.sizeOf(context).width * 0.76,
            ),
            padding: const EdgeInsets.fromLTRB(11, 7, 11, 6),
            decoration: BoxDecoration(
              color: isMine ? PlantColors.bubbleSent : PlantColors.bubbleReceived,
              borderRadius: BorderRadius.all(radius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MessageContent(message: message, isMine: isMine),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      _formatTime(message.sentAt),
                      style: PlantText.micro(
                        size: 11,
                        color: isMine ? PlantColors.brandDeep.withValues(alpha: 0.7) : PlantColors.inkMuted,
                      ),
                    ),
                    if (isMine) ...[
                      const SizedBox(width: 3),
                      const Icon(Icons.done_all_rounded, size: 14, color: PlantColors.readTick),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
    );

    final author = message.sender;
    final withAuthor = !showAuthor || isMine || author == null ? bubble : _withAuthorName(bubble, author);
    if (!animateIn) return withAuthor;
    return FadeSlideIn(
      offset: const Offset(0, 0.2),
      duration: const Duration(milliseconds: 190),
      child: withAuthor,
    );
  }

  Widget _withAuthorName(Widget bubble, MessageAuthor author) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PlantAvatar(
                image: author.avatarProvider(),
                label: author.nickname,
                icon: Icons.person_rounded,
                radius: 9,
                ring: false,
              ),
              const SizedBox(width: 6),
              Text(
                author.nickname,
                style: PlantText.micro(size: 11.5, color: PlantColors.brandDeep.withValues(alpha: 0.75)),
              ),
            ],
          ),
        ),
        bubble,
      ],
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
      MessageType.text => Text(message.content, style: PlantText.body(size: 15, color: PlantColors.ink, height: 1.35)),
      MessageType.photo => _PhotoContent(path: message.content),
      MessageType.videoCircle => VideoCircleBubble(path: message.content),
      MessageType.file => _FileContent(fileName: message.fileName ?? 'Файл', fileUrl: message.content, isMine: isMine),
    };
  }
}

class _PhotoContent extends StatefulWidget {
  const _PhotoContent({required this.path});

  final String path;

  @override
  State<_PhotoContent> createState() => _PhotoContentState();
}

class _PhotoContentState extends State<_PhotoContent> {
  int _attempt = 0;

  void _retry() {
    final provider = mediaImageProvider(widget.path);
    if (provider != null) imageCache.evict(provider);
    setState(() => _attempt++);
  }

  void _openFullScreen() {
    final provider = mediaImageProvider(widget.path);
    if (provider == null) return;
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xF20B140F),
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              child: InteractiveViewer(
                maxScale: 4,
                child: Center(
                  child: Image(
                    image: provider,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: IconButton(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = mediaImageProvider(widget.path);
    if (provider == null) return _missing();

    return GestureDetector(
      onTap: _openFullScreen,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320, minWidth: 180),
          child: Image(
            key: ValueKey(_attempt),
            image: provider,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return _Placeholder(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: progress.expectedTotalBytes == null
                        ? null
                        : progress.cumulativeBytesLoaded / progress.expectedTotalBytes!,
                    color: PlantColors.inkMuted,
                  ),
                ),
              );
            },
            errorBuilder: (_, __, ___) => _broken(),
          ),
        ),
      ),
    );
  }

  Widget _placeholderShell(Widget child) => _Placeholder(child: child);

  Widget _missing() =>
      _placeholderShell(Text('Фото недоступно', style: PlantText.body(size: 13, color: PlantColors.inkMuted)));

  Widget _broken() => _placeholderShell(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.broken_image_outlined, size: 22, color: PlantColors.inkMuted),
        const SizedBox(height: 6),
        Text('Не загрузилось', style: PlantText.body(size: 13, color: PlantColors.inkMuted)),
        const SizedBox(height: 2),
        GestureDetector(
          onTap: _retry,
          child: Text(
            'Повторить',
            style: PlantText.body(size: 13, color: PlantColors.brand).copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      height: 165,
      alignment: Alignment.center,
      color: PlantColors.surfaceMuted,
      child: child,
    );
  }
}

/// Видеокружок.
class VideoCircleBubble extends StatelessWidget {
  const VideoCircleBubble({super.key, required this.path});

  final String path;

  Future<void> _openVideo() async {
    final resolved = resolveMediaUrl(path) ?? path;
    if (resolved.startsWith('data:')) {
      final comma = resolved.indexOf(',');
      if (comma == -1) return;
      final bytes = base64Decode(resolved.substring(comma + 1));
      final tempFile = File('${Directory.systemTemp.path}/video_${DateTime.now().millisecondsSinceEpoch}.mp4');
      await tempFile.writeAsBytes(bytes);
      final uri = Uri.file(tempFile.path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    final uri = Uri.parse(resolved);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openVideo,
      child: Container(
        width: 136,
        height: 136,
        decoration: const BoxDecoration(shape: BoxShape.circle, gradient: PlantColors.brandGradient),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.play_arrow_rounded, size: 46, color: Colors.white.withValues(alpha: 0.95)),
            Positioned(
              bottom: 16,
              child: Text('видеокружок', style: PlantText.micro(size: 10, color: Colors.white.withValues(alpha: 0.85))),
            ),
          ],
        ),
      ),
    );
  }
}

class _FileContent extends StatelessWidget {
  const _FileContent({required this.fileName, required this.fileUrl, required this.isMine});

  final String fileName;
  final String fileUrl;
  final bool isMine;

  Future<void> _openFile() async {
    final resolved = resolveMediaUrl(fileUrl);
    if (resolved == null) return;
    if (resolved.startsWith('data:')) {
      final comma = resolved.indexOf(',');
      if (comma == -1) return;
      final bytes = base64Decode(resolved.substring(comma + 1));
      final tempFile = File('${Directory.systemTemp.path}/${fileName.replaceAll(RegExp(r'[^\w.\-]'), '_')}');
      await tempFile.writeAsBytes(bytes);
      final uri = Uri.file(tempFile.path);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    final uri = Uri.parse(resolved);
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
