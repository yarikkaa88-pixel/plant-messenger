import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_typography.dart';
import 'plant_glass.dart';

/// Поле поиска в стиле Telegram: плоская серая «пилюля».
class PlantSearchField extends StatefulWidget {
  const PlantSearchField({
    super.key,
    required this.hint,
    required this.onChanged,
    this.controller,
  });

  final String hint;
  final ValueChanged<String> onChanged;
  final TextEditingController? controller;

  @override
  State<PlantSearchField> createState() => _PlantSearchFieldState();
}

class _PlantSearchFieldState extends State<PlantSearchField> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: PlantColors.limeLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _focused ? PlantColors.accent : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.search_rounded,
            size: 20,
            color: PlantColors.muted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              cursorColor: PlantColors.accentDeep,
              style: PlantText.body(size: 15, weight: FontWeight.w400),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: PlantText.body(
                  size: 15,
                  color: PlantColors.muted,
                  weight: FontWeight.w400,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if ((widget.controller?.text ?? '').isNotEmpty)
            GestureDetector(
              onTap: () {
                widget.controller?.clear();
                widget.onChanged('');
              },
              child: const Icon(
                Icons.close_rounded,
                size: 18,
                color: PlantColors.muted,
              ),
            ),
        ],
      ),
    );
  }
}

/// Полоса эмодзи-реакций на стеклянных «пилюлях».
class ReactionBar extends StatelessWidget {
  const ReactionBar({
    super.key,
    required this.reactions,
    required this.currentUserId,
    required this.onReact,
  });

  final Map<String, List<String>> reactions;
  final String currentUserId;
  final ValueChanged<String> onReact;

  static const emojis = ['👍', '❤️', '🔥', '🌿', '😂', '👏'];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ...emojis.map((emoji) {
          final count = reactions[emoji]?.length ?? 0;
          final mine = reactions[emoji]?.contains(currentUserId) ?? false;
          return GestureDetector(
            onTap: () => onReact(emoji),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: mine ? PlantColors.accent : PlantColors.limeLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                count > 0 ? '$emoji $count' : emoji,
                style: PlantText.body(
                  size: 13.5,
                  color: mine ? Colors.white : PlantColors.darkGreen,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Стеклянная панель ввода сообщения с кнопками вложений и отправки.
class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onAttachFile,
    required this.onAttachPhoto,
    required this.onAttachVideoCircle,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onAttachFile;
  final VoidCallback onAttachPhoto;
  final VoidCallback onAttachVideoCircle;

  void _openAttachMenu(BuildContext context) {
    showPlantSheet<void>(
      context,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlantSheetAction(
            icon: Icons.photo_library_rounded,
            label: 'Фото',
            subtitle: 'Отправить изображение',
            onTap: () {
              Navigator.of(context).pop();
              onAttachPhoto();
            },
          ),
          PlantSheetAction(
            icon: Icons.videocam_rounded,
            label: 'Видеокружок',
            subtitle: 'Записать видео-сообщение',
            onTap: () {
              Navigator.of(context).pop();
              onAttachVideoCircle();
            },
          ),
          PlantSheetAction(
            icon: Icons.attach_file_rounded,
            label: 'Файл',
            subtitle: 'Прикрепить документ',
            onTap: () {
              Navigator.of(context).pop();
              onAttachFile();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + bottomInset),
      decoration: const BoxDecoration(
        color: PlantColors.lime,
        border: Border(
          top: BorderSide(color: PlantColors.divider, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            onPressed: () => _openAttachMenu(context),
            icon: const Icon(Icons.attach_file_rounded, size: 24),
            color: PlantColors.muted,
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: PlantColors.limeLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: TextField(
                controller: controller,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                cursorColor: PlantColors.accentDeep,
                style: PlantText.body(size: 15.5, weight: FontWeight.w400),
                decoration: InputDecoration(
                  hintText: 'Сообщение',
                  hintStyle: PlantText.body(
                    size: 15,
                    color: PlantColors.muted,
                    weight: FontWeight.w400,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onSubmitted: (_) => onSend(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: PlantColors.accent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onSend,
              child: const SizedBox(
                width: 46,
                height: 46,
                child: Icon(Icons.send_rounded, color: Colors.white, size: 21),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


