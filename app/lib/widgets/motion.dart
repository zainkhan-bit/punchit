import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  final double offset;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 18,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: child,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, offset.clamp(0, 8).toDouble() * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}

class AnimatedCount extends StatelessWidget {
  final double value;
  final String Function(double value) format;
  final TextStyle? style;

  const AnimatedCount({
    super.key,
    required this.value,
    required this.format,
    this.style,
  });

  @override
  Widget build(BuildContext context) => Text(format(value), style: style);
}

class PressScale extends StatelessWidget {
  final Widget child;
  final bool enabled;
  final double scale;

  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.scale = 0.97,
  });

  @override
  Widget build(BuildContext context) => child;
}

class Shimmer extends StatelessWidget {
  final Widget child;

  const Shimmer({super.key, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

class SkeletonBox extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;

  const SkeletonBox({
    super.key,
    required this.height,
    this.width,
    this.radius = AppDimensions.cardRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width ?? double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  final int count;
  final double itemHeight;
  final double spacing;

  const SkeletonList({
    super.key,
    this.count = 3,
    this.itemHeight = 92,
    this.spacing = 10,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      primary: false,
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            Padding(
              padding: EdgeInsets.only(bottom: spacing),
              child: SkeletonBox(height: itemHeight),
            ),
        ],
      ),
    );
  }
}

class Tilt3D extends StatelessWidget {
  final Widget child;
  final double maxTilt;
  final BorderRadius borderRadius;

  const Tilt3D({
    super.key,
    required this.child,
    this.maxTilt = 0.12,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  Widget build(BuildContext context) => child;
}

class FlipIn3D extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const FlipIn3D({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 750),
  });

  @override
  Widget build(BuildContext context) => child;
}

class PressDepth extends StatelessWidget {
  final Widget child;
  final bool pressed;
  final Color edgeColor;
  final double depth;
  final BorderRadius borderRadius;

  const PressDepth({
    super.key,
    required this.child,
    required this.pressed,
    required this.edgeColor,
    this.depth = 5,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
  });

  @override
  Widget build(BuildContext context) => child;
}
