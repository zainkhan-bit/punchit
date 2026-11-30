import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../models/models.dart';

class ItemAvatar extends StatelessWidget {
  final MenuItem item;
  final double? width;
  final double height;
  final double radius;

  const ItemAvatar({
    super.key,
    required this.item,
    this.width,
    required this.height,
    this.radius = AppDimensions.buttonRadius,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = item.name.trim();
    final avatar = ExcludeSemantics(
      child: Material(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: SizedBox.square(
              dimension: height * 0.55,
              child: FittedBox(
                fit: BoxFit.contain,
                child: Text(
                  name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return HeroMode(
      enabled: !MediaQuery.disableAnimationsOf(context),
      child: Hero(tag: 'menu-item-${item.id}', child: avatar),
    );
  }
}
