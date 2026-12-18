import 'package:flutter/material.dart';

/// Длительности и кривые анимаций.
///
/// Держим движение коротким: интерфейс должен отвечать, а не представление
/// устраивать. Всё, что дольше 320 мс, ощущается медленным.
abstract final class PlantMotion {
  static const fast = Duration(milliseconds: 130);
  static const base = Duration(milliseconds: 210);
  static const slow = Duration(milliseconds: 300);

  /// Основная кривая: быстрый старт, мягкое торможение.
  static const curve = Cubic(0.22, 0.61, 0.36, 1);

  /// Кривая для появления элементов.
  static const enter = Cubic(0.16, 1, 0.3, 1);
}

/// Переход между экранами: лёгкий подъём + проявление.
///
/// Ставится в тему, поэтому все `MaterialPageRoute` получают его
/// автоматически, без правок на экранах.
class PlantPageTransitionsBuilder extends PageTransitionsBuilder {
  const PlantPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final entering = CurvedAnimation(
      parent: animation,
      curve: PlantMotion.enter,
      reverseCurve: Curves.easeInCubic,
    );

    return FadeTransition(
      opacity: entering,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(entering),
        child: child,
      ),
    );
  }
}

/// Уменьшение при нажатии — самый дешёвый способ дать тактильную отдачу.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final BorderRadius? borderRadius;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _set(bool value) {
    if (widget.onTap == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: PlantMotion.fast,
        curve: PlantMotion.curve,
        child: widget.child,
      ),
    );
  }
}

/// Появление элемента со сдвигом: список «собирается» сверху вниз.
///
/// Задержка ограничена, чтобы длинный список не задерживал нижние строки.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = const Offset(0, 0.12),
    this.delayStep = 35,
    this.maxDelay = 210,
    this.duration = PlantMotion.slow,
    this.animate = true,
  });

  final Widget child;
  final int index;
  final Offset offset;
  final int delayStep;
  final int maxDelay;
  final Duration duration;

  /// Строки, попавшие в кадр во время прокрутки, не должны проигрывать
  /// появление: иначе список мигает при каждом проходе.
  final bool animate;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final int _delay = (widget.index * widget.delayStep).clamp(
    0,
    widget.maxDelay,
  );
  late final int _total = _delay + widget.duration.inMilliseconds;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );

  // Задержка живёт внутри кривой, а не в таймере: анимация остаётся
  // предсказуемой в тестах и не копит отложенные задачи.
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _total == 0 ? 0 : _delay / _total,
      1,
      curve: PlantMotion.enter,
    ),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant FadeSlideIn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.animate && !_controller.isCompleted) _controller.value = 1;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) return widget.child;
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(
            widget.offset.dx * 40 * (1 - _curve.value),
            widget.offset.dy * 40 * (1 - _curve.value),
          ),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Список, который анимирует появление строк только до первого скролла.
///
/// `ListView` строит строки по мере прокрутки, и каждая новая строка заново
/// проигрывала бы появление — на вебе это читается как дёрганое мигание.
class ScrollAwareAnimate extends StatefulWidget {
  const ScrollAwareAnimate({super.key, required this.builder});

  final Widget Function(BuildContext context, bool animate) builder;

  @override
  State<ScrollAwareAnimate> createState() => _ScrollAwareAnimateState();
}

class _ScrollAwareAnimateState extends State<ScrollAwareAnimate> {
  bool _scrolled = false;

  bool _onScroll(ScrollNotification notification) {
    if (!_scrolled && notification is ScrollUpdateNotification) {
      setState(() => _scrolled = true);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: widget.builder(context, !_scrolled),
    );
  }
}
