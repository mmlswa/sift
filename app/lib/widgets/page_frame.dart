import 'package:flutter/material.dart';

/// 正文最大宽度。鸿蒙平板、折叠屏展开态下，单列内容不该被拉成整屏宽：
/// 一行超过 40 个汉字就很难换行阅读，页面两侧也会空得难受。
const double kPageMaxWidth = 760;

/// 表单、设置这类以列表为主的页面窄一点更稳。
const double kFormMaxWidth = 720;

/// 阅读页正文的舒适行宽。
const double kReadingMaxWidth = 680;

/// 给页面内容加一个居中的宽度上限。手机上不产生任何视觉变化，
/// 只在宽屏上生效。
class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.child,
    this.maxWidth = kPageMaxWidth,
    this.shrinkWrapHeight = false,
  });

  final Widget child;
  final double maxWidth;

  /// 放在 Scaffold.bottomNavigationBar 这种按内容量高度的位置时打开，
  /// 否则定宽的 Center 会撑满整屏，把页面主体挤没。
  final bool shrinkWrapHeight;

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: shrinkWrapHeight ? 1.0 : null,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
