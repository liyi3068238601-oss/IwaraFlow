import 'package:flutter/material.dart';

/// 樱粉流体页面转场路由：轻量水平滑入 + 淡入 + 底层微视差，兼容系统减少动画开关。
class SakuraPageRoute<T> extends PageRouteBuilder<T> {
  SakuraPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog,
  }) : super(
         transitionDuration: const Duration(milliseconds: 260),
         reverseTransitionDuration: const Duration(milliseconds: 220),
         pageBuilder: (context, animation, secondaryAnimation) =>
             builder(context),
         transitionsBuilder: (context, animation, secondaryAnimation, child) =>
             _buildTransition(context, animation, secondaryAnimation, child),
       );

  static Widget _buildTransition(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final curvedIn = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    final curvedOut = CurvedAnimation(
      parent: secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    final incomingSlide = Tween<Offset>(
      begin: const Offset(0.08, 0),
      end: Offset.zero,
    ).animate(curvedIn);
    final outgoingParallax = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.04, 0),
    ).animate(curvedOut);

    return SlideTransition(
      position: outgoingParallax,
      child: FadeTransition(
        opacity: curvedIn,
        child: SlideTransition(
          position: incomingSlide,
          child: child,
        ),
      ),
    );
  }
}

/// 全局主题级页面转场器，让所有标准路由默认保持一致的柔和过渡效果。
class SakuraPageTransitionsBuilder extends PageTransitionsBuilder {
  const SakuraPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SakuraPageRoute._buildTransition(
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}
