import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';
import 'plant_glass.dart';

/// Поле поиска.
///
/// В покое — мягкая плашка, в фокусе — белый фон с зелёной рамкой.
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
    return AnimatedContainer(
      duration: PlantMotion.base,
      curve: PlantMotion.curve,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: _focused ? PlantColors.surface : PlantColors.surfaceMuted,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _focused ? PlantColors.brand : PlantColors.hairline,
          width: _focused ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 20,
            color: _focused ? PlantColors.brand : PlantColors.inkMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: (value) {
                widget.onChanged(value);
                setState(() {});
              },
              cursorColor: PlantColors.brand,
              style: PlantText.body(size: 15),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: PlantText.body(
                  size: 15,
                  color: PlantColors.inkMuted,
                ),
                isDense: true,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          AnimatedOpacity(
            duration: PlantMotion.fast,
            opacity: (widget.controller?.text ?? '').isNotEmpty ? 1 : 0,
            child: IgnorePointer(
              ignoring: (widget.controller?.text ?? '').isEmpty,
              child: GestureDetector(
                onTap: () {
                  widget.controller?.clear();
                  widget.onChanged('');
                  setState(() {});
                },
                child: const Padding(
                  padding: EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.cancel_rounded,
                    size: 18,
                    color: PlantColors.inkMuted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Полоса реакций.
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
          return PressableScale(
            onTap: () => onReact(emoji),
            scale: 0.92,
            child: AnimatedContainer(
              duration: PlantMotion.base,
              curve: PlantMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: mine ? PlantColors.brand : PlantColors.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: mine ? PlantColors.brand : PlantColors.hairline,
                ),
              ),
              child: Text(
                count > 0 ? '$emoji $count' : emoji,
                style: PlantText.body(
                  size: 13.5,
                  color: mine ? Colors.white : PlantColors.ink,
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

/// Панель ввода сообщения.
///
/// Кнопка отправки «оживает», когда есть текст: меняет цвет и чуть
/// увеличивается — понятно, что действие доступно.
class ChatInputBar extends StatefulWidget {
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

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final _focusNode = FocusNode();
  bool _focused = false;
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(() {
      if (_focused != _focusNode.hasFocus) {
        setState(() => _focused = _focusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _openAttachMenu(BuildContext context) {
    setState(() => _menuOpen = true);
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
              widget.onAttachPhoto();
            },
          ),
          PlantSheetAction(
            icon: Icons.videocam_rounded,
            label: 'Видеокружок',
            subtitle: 'Записать видео-сообщение',
            onTap: () {
              Navigator.of(context).pop();
              widget.onAttachVideoCircle();
            },
          ),
          PlantSheetAction(
            icon: Icons.attach_file_rounded,
            label: 'Файл',
            subtitle: 'Прикрепить документ',
            onTap: () {
              Navigator.of(context).pop();
              widget.onAttachFile();
            },
          ),
        ],
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _menuOpen = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + bottomInset),
      decoration: const BoxDecoration(
        color: PlantColors.surface,
        border: Border(top: BorderSide(color: PlantColors.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          PressableScale(
            onTap: () => _openAttachMenu(context),
            scale: 0.9,
            child: AnimatedRotation(
              turns: _menuOpen ? 0.125 : 0,
              duration: PlantMotion.base,
              curve: PlantMotion.curve,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: PlantColors.surfaceMuted,
                ),
                child: const Icon(
                  Icons.add_rounded,
                  size: 23,
                  color: PlantColors.inkSoft,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: AnimatedContainer(
              duration: PlantMotion.base,
              curve: PlantMotion.curve,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: _focused ? PlantColors.surface : PlantColors.surfaceMuted,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: _focused ? PlantColors.brand : PlantColors.hairline,
                  width: _focused ? 1.6 : 1,
                ),
              ),
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 5,
                cursorColor: PlantColors.brand,
                style: PlantText.body(size: 15.5),
                decoration: InputDecoration(
                  hintText: 'Сообщение',
                  hintStyle: PlantText.body(
                    size: 15,
                    color: PlantColors.inkMuted,
                  ),
                  isDense: true,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
                onSubmitted: (_) => widget.onSend(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.controller,
            builder: (context, value, _) {
              final active = value.text.trim().isNotEmpty;
              return PressableScale(
                onTap: widget.onSend,
                scale: 0.9,
                child: AnimatedContainer(
                  duration: PlantMotion.base,
                  curve: PlantMotion.curve,
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: active ? PlantColors.accentGradient : null,
                    color: active ? null : PlantColors.surfaceMuted,
                    boxShadow: active ? PlantColors.shadowAccent : null,
                  ),
                  child: AnimatedScale(
                    scale: active ? 1 : 0.92,
                    duration: PlantMotion.base,
                    curve: PlantMotion.curve,
                    child: Icon(
                      Icons.arrow_upward_rounded,
                      size: 22,
                      color: active ? Colors.white : PlantColors.inkMuted,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
