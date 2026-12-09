import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// 左右拖动的容器：卡片跟着手指走，背后露出对应的动作提示。
///
/// 松手时位移超过 104pt 或甩得够快就执行动作，否则弹回原位。
/// 执行成功会整页滑出再淡入回来，让用户确认这一下真的生效了。
class SwipeablePage extends StatefulWidget {
  const SwipeablePage({
    super.key,
    required this.child,
    required this.onSave,
    required this.onLater,
  });

  final Widget child;

  /// 左滑：收藏。
  final VoidCallback onSave;

  /// 右滑：稍后再看。
  final VoidCallback onLater;

  @override
  State<SwipeablePage> createState() => _SwipeablePageState();
}

class _SwipeablePageState extends State<SwipeablePage>
    with SingleTickerProviderStateMixin {
  static const double _threshold = 104;

  AnimationController? _ctrl;
  double _dx = 0;
  double _from = 0;
  double _to = 0;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        final controller = _ctrl;
        if (controller == null) return;
        setState(() {
          _dx = _from +
              (_to - _from) * Curves.easeOutCubic.transform(controller.value);
        });
      });
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  void _runTo(double target, {VoidCallback? onDone}) {
    final controller = _ctrl;
    if (controller == null) return;
    _from = _dx;
    _to = target;
    controller.reset();
    controller.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _dx = _to);
      onDone?.call();
    });
  }

  void _onUpdate(DragUpdateDetails details) {
    _ctrl?.stop();
    setState(() => _dx += details.delta.dx);
  }

  void _onEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final passed = _dx.abs() > _threshold || velocity.abs() > 700;
    if (!passed) {
      _runTo(0);
      return;
    }
    final toLeft = _dx < 0;
    final width = MediaQuery.of(context).size.width;
    HapticFeedback.lightImpact();
    _runTo((toLeft ? -1 : 1) * width * 1.1, onDone: () {
      setState(() {
        _dx = 0;
        _hidden = true;
      });
      if (toLeft) {
        widget.onSave();
      } else {
        widget.onLater();
      }
      Future.delayed(const Duration(milliseconds: 260), () {
        if (mounted) setState(() => _hidden = false);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final progress = (_dx.abs() / _threshold).clamp(0.0, 1.0);
    final toLeft = _dx < 0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragUpdate: _onUpdate,
      onHorizontalDragEnd: _onEnd,
      child: Stack(
        children: [
          // 背后的动作提示，透明度跟着位移走
          if (progress > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: Align(
                  alignment:
                      toLeft ? Alignment.centerRight : Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 30),
                    child: Opacity(
                      opacity: progress,
                      child: _ActionHint(
                        icon: toLeft ? Icons.bookmark_border : Icons.schedule,
                        label: toLeft ? '收藏' : '稍后再看',
                        armed: progress >= 1,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          AnimatedOpacity(
            opacity: _hidden ? 0 : 1,
            duration: const Duration(milliseconds: 220),
            child: Transform.translate(
              offset: Offset(_dx, 0),
              child: Transform.rotate(
                angle: _dx / width * 0.05,
                child: Transform.scale(
                  scale: 1 - progress * 0.03,
                  child: SizedBox(
                    width: double.infinity,
                    child: widget.child,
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

class _ActionHint extends StatelessWidget {
  const _ActionHint({
    required this.icon,
    required this.label,
    required this.armed,
  });

  final IconData icon;
  final String label;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final color = armed ? kInk : kSecondary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: armed ? kInk : kHairline, width: armed ? 1.6 : 1),
            color: armed ? kInk : Colors.transparent,
          ),
          child: Icon(icon, size: 20, color: armed ? Colors.white : kSecondary),
        ),
        const SizedBox(height: 10),
        Text(
          armed ? '松手$label' : label,
          style: siftText(
            size: 11.5,
            weight: armed ? FontWeight.w600 : FontWeight.w400,
            spacing: 0.8,
            color: color,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}
