import 'package:flutter/material.dart';

import '../theme/plant_colors.dart';
import '../theme/plant_motion.dart';
import '../theme/plant_typography.dart';

/// Поле ввода PLANT.
///
/// Мягкая заливка в покое, белый фон и зелёная рамка в фокусе — состояние
/// читается сразу, но без резких переходов.
class PlantInput extends StatefulWidget {
  const PlantInput({
    super.key,
    required this.hint,
    this.obscureText = false,
    this.keyboardType,
    this.controller,
    this.icon,
    this.textInputAction,
    this.onSubmitted,
    this.autofocus = false,
    this.maxLength,
  });

  final String hint;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextEditingController? controller;
  final IconData? icon;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;

  /// Жёсткий лимит ввода: лишнее просто не печатается. Сервер проверяет то же
  /// ограничение, здесь оно нужно, чтобы человек не узнавал о нём после отправки.
  final int? maxLength;

  @override
  State<PlantInput> createState() => _PlantInputState();
}

class _PlantInputState extends State<PlantInput> {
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      decoration: BoxDecoration(
        color: _focused ? PlantColors.surface : PlantColors.surfaceMuted,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: _focused ? PlantColors.brand : PlantColors.hairline,
          width: _focused ? 1.6 : 1,
        ),
        boxShadow: _focused ? PlantColors.shadowSoft : null,
      ),
      child: Row(
        children: [
          if (widget.icon != null) ...[
            Icon(
              widget.icon,
              size: 20,
              color: _focused ? PlantColors.brand : PlantColors.inkMuted,
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              obscureText: widget.obscureText,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              onSubmitted: widget.onSubmitted,
              autofocus: widget.autofocus,
              maxLength: widget.maxLength,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              cursorColor: PlantColors.brand,
              cursorRadius: const Radius.circular(2),
              style: PlantText.body(size: 15.5),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: PlantText.body(
                  size: 15,
                  color: PlantColors.inkMuted,
                ),
                isDense: true,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Поле с меткой сверху.
class PlantLabeledInput extends StatelessWidget {
  const PlantLabeledInput({
    super.key,
    required this.label,
    required this.hint,
    this.controller,
    this.icon,
    this.maxLines = 1,
    this.keyboardType,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final TextEditingController? controller;
  final IconData? icon;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 7),
          child: Text(
            label,
            style: PlantText.caption(
              size: 12.5,
              color: PlantColors.inkSoft,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: PlantColors.surfaceMuted,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: PlantColors.hairline),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 15),
                  child: Icon(icon, size: 19, color: PlantColors.inkMuted),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: TextField(
                  controller: controller,
                  maxLines: maxLines,
                  keyboardType: keyboardType,
                  onSubmitted: onSubmitted,
                  cursorColor: PlantColors.brand,
                  style: PlantText.body(size: 15.5),
                  decoration: InputDecoration(
                    hintText: hint,
                    hintStyle: PlantText.body(
                      size: 15,
                      color: PlantColors.inkMuted,
                    ),
                    isDense: true,
                    filled: false,
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
