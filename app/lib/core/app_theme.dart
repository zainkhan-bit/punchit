import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // PunchIt Emerald Fusion V3 SaaS Palette
  static const emeraldPrimary = Color(0xFF047857); // Light primary
  static const emeraldDarkPrimary = Color(0xFF34D399); // Dark primary
  static const mintGreen = Color(0xFF34D399); // Backward compatibility alias
  static const forestGreen = Color(0xFF047857); // Backward compatibility alias
  static const mintAccent = Color(0xFF34D399);

  static const background = Color(0xFFF5F7F6); // Light background (#F5F7F6)
  static const darkBackground = Color(0xFF101816); // Dark background (#101816)
  static const card = Colors.white; // Light surface (#FFFFFF)
  static const darkCard = Color(0xFF1B2521); // Dark surface (#1B2521)

  static const primary = emeraldPrimary;
  static const secondary = emeraldDarkPrimary;
  static const darkGreen = emeraldPrimary;
  static const green = Color(0xFF059669);

  static const successBg = Color(0xFFD1FAE5);
  static const peach = Color(0xFFFFF0E5);
  static const warningBg = Color(0xFFFEF3C7);
  static const warningText = Color(0xFFB45309);

  static const textPrimary = Color(0xFF111827); // Light text (#111827)
  static const darkTextPrimary = Color(0xFFF8FAFC); // Dark text (#F8FAFC)
  static const textSecondary = Color(0xFF64748B); // Secondary text light (#64748B)
  static const darkTextSecondary = Color(0xFFA3B3AB); // Secondary text dark (#A3B3AB)

  static const divider = Color(0xFFE2E8F0); // Borders light (#E2E8F0)
  static const darkDivider = Color(0xFF2E3C35); // Borders dark (#2E3C35)

  static const primaryLight = Color(0xFF059669);
  static const darkGreenLight = Color(0xFF065F46);
  static const darkGreenDeep = Color(0xFF022C22);
  static const skeleton = Color(0xFFE2E8F0);

  static const free = Color(0xFF10B981);
  static const occupied = Color(0xFFEF4444);
  static const billed = Color(0xFFF59E0B);

  // Foreground and container pairs for operational status labels.
  static const lightSuccess = (foreground: Color(0xFF065F46), background: successBg);
  static const darkSuccess = (foreground: Color(0xFF6EE7B7), background: Color(0xFF064E3B));
  static const lightWarning = (foreground: Color(0xFF92400E), background: warningBg);
  static const darkWarning = (foreground: Color(0xFFFCD34D), background: Color(0xFF451A03));
  static const lightError = (foreground: Color(0xFF991B1B), background: Color(0xFFFEE2E2));
  static const darkError = (foreground: Color(0xFFFECACA), background: Color(0xFF450A0A));
}

class AppGradients {
  AppGradients._();

  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, AppColors.emeraldPrimary],
  );

  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.darkGreenLight,
      AppColors.emeraldPrimary,
      AppColors.darkGreenDeep,
    ],
  );

  static const mintHero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF34D399), Color(0xFF047857)],
  );

  static const badge = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF34D399), Color(0xFF059669)],
  );
}

class AppShadows {
  AppShadows._();

  static const card = [
    BoxShadow(color: Color(0x0F047857), blurRadius: 16, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x08000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const soft = [
    BoxShadow(color: Color(0x0A047857), blurRadius: 10, offset: Offset(0, 4)),
  ];

  static const button = [
    BoxShadow(color: Color(0x33047857), blurRadius: 14, offset: Offset(0, 6)),
  ];

  static const hero = [
    BoxShadow(color: Color(0x3B047857), blurRadius: 24, offset: Offset(0, 12)),
  ];

  static const nav = [
    BoxShadow(color: Color(0x14000000), blurRadius: 16, offset: Offset(0, -4)),
  ];
}

class AppDimensions {
  AppDimensions._();

  static const screenPadding = 16.0;
  static const cardRadius = 12.0;
  static const buttonRadius = 10.0;
  static const minTouchTarget = 48.0;
}

class AppTheme {
  /// Tighter spacing and slightly smaller text for short screens (a phone on its side).
  static ThemeData compact(ThemeData t) => t.copyWith(
        visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textTheme: t.textTheme.apply(fontSizeFactor: 0.9),
        inputDecorationTheme: t.inputDecorationTheme.copyWith(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        listTileTheme: t.listTileTheme.copyWith(dense: true),
      );

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final background = isDark ? AppColors.darkBackground : AppColors.background;
    final primary = isDark ? AppColors.emeraldDarkPrimary : AppColors.emeraldPrimary;
    final scheme = ColorScheme.fromSeed(
      seedColor: primary,
      brightness: brightness,
      primary: primary,
      onPrimary: isDark ? AppColors.darkBackground : Colors.white,
      secondary: isDark ? AppColors.emeraldPrimary : AppColors.emeraldDarkPrimary,
      onSecondary: isDark ? Colors.white : AppColors.textPrimary,
      surface: isDark ? AppColors.darkCard : AppColors.card,
      onSurface: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
      onSurfaceVariant:
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
      outlineVariant: isDark ? AppColors.darkDivider : AppColors.divider,
    );
    const cardCorners = BorderRadius.all(Radius.circular(AppDimensions.cardRadius));
    const buttonCorners = BorderRadius.all(Radius.circular(AppDimensions.buttonRadius));
    const buttonShape = RoundedRectangleBorder(borderRadius: buttonCorners);
    const buttonMinimum = Size(64, AppDimensions.minTouchTarget);

    OutlineInputBorder fieldBorder(Color color, {double width = 1}) {
      return OutlineInputBorder(
        borderRadius: cardCorners,
        borderSide: BorderSide(color: color, width: width),
      );
    }

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: background,
      fontFamily: 'Inter',
      colorScheme: scheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: cardCorners),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: buttonMinimum,
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
          shape: buttonShape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: buttonMinimum, shape: buttonShape),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: buttonMinimum, shape: buttonShape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: buttonMinimum, shape: buttonShape),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        border: fieldBorder(scheme.outlineVariant),
        enabledBorder: fieldBorder(scheme.outlineVariant),
        focusedBorder: fieldBorder(scheme.primary, width: 2),
        errorBorder: fieldBorder(scheme.error),
        focusedErrorBorder: fieldBorder(scheme.error, width: 2),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.primary,
        contentTextStyle: TextStyle(color: scheme.onPrimary),
        shape: buttonShape,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, thickness: 1),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: scheme.onSurface,
        displayColor: scheme.onSurface,
      ),
    );
  }
}

String countLabel(int n, String noun) => n == 1 ? '1 $noun' : '$n ${noun}s';

String rs(double amount) {
  final rounded = amount.round();
  if (rounded < 0) return '-${rs(-rounded.toDouble())}';
  final s = rounded.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final fromEnd = s.length - i;
    buf.write(s[i]);
    if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
  }
  return 'Rs ${buf.toString()}';
}

const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December',
];

String timeLabel(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$hour:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
}

String longDateLabel(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

String shortDateLabel(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}';

String monthLabel(DateTime d) => '${_months[d.month - 1]} ${d.year}';
