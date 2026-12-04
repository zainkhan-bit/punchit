import 'package:flutter/material.dart';

/// The PunchIt logo, decoded at the size it is shown (not the 1024px source).
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 88});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/branding/logo.png',
        width: size,
        height: size,
        cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
        semanticLabel: 'PunchIt logo',
      );
}

/// Small credits line for the login screen and the drawer.
class CreditsLine extends StatelessWidget {
  const CreditsLine({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Text(
      'Developed by M. Zain Khan & Sameer Abdullah',
      textAlign: TextAlign.center,
      // Plain onSurfaceVariant is 4.42:1 on the light background; small text needs 4.5:1.
      style: theme.textTheme.bodySmall?.copyWith(
        color: Color.lerp(scheme.onSurfaceVariant, scheme.onSurface, 0.25),
      ),
    );
  }
}
