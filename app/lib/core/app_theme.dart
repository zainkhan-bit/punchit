import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Fusion Mint & Forest Green SaaS Palette
  static const forestGreen = Color(0xFF0F382C);
  static const darkForestGreen = Color(0xFF09251D);
  static const mintGreen = Color(0xFF00E676);
  static const mintAccent = Color(0xFF00C853);
  static const mintLight = Color(0xFFE0F7FA);

  static const background = Color(0xFFF4F7F5);
  static const darkBackground = Color(0xFF0D1411);
  static const card = Colors.white;
  static const darkCard = Color(0xFF16221D);

  static const primary = forestGreen;
  static const secondary = mintGreen;
  static const darkGreen = forestGreen;
  static const green = Color(0xFF2A7152);

  static const successBg = Color(0xFFE8F8EE);
  static const peach = Color(0xFFFFF0E5);
  static const warningBg = Color(0xFFFFF6DC);
  static const warningText = Color(0xFF8A6A1F);
  static const textPrimary = Color(0xFF1C2822);
  static const darkTextPrimary = Color(0xFFE2EBE6);
  static const textSecondary = Color(0xFF6B7C73);
  static const darkTextSecondary = Color(0xFF90A499);
  static const divider = Color(0xFFE0E7E3);
  static const darkDivider = Color(0xFF23332B);

  static const primaryLight = Color(0xFF195543);
  static const darkGreenLight = Color(0xFF1C4739);
  static const darkGreenDeep = Color(0xFF09251D);
  static const skeleton = Color(0xFFE2EAE5);

  static const free = Color(0xFF00C853);
  static const occupied = Color(0xFFD32F2F);
  static const billed = Color(0xFFF57C00);
}

class AppGradients {
  AppGradients._();

  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, AppColors.forestGreen],
  );

  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      AppColors.darkGreenLight,
      AppColors.forestGreen,
      AppColors.darkGreenDeep,
    ],
  );

  static const mintHero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00E676), Color(0xFF00B0FF)],
  );

  static const badge = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00E676), Color(0xFF00C853)],
  );
}

class AppShadows {
  AppShadows._();

  static const card = [
    BoxShadow(color: Color(0x0F0F382C), blurRadius: 18, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x08000000), blurRadius: 3, offset: Offset(0, 1)),
  ];

  static const soft = [
    BoxShadow(color: Color(0x0A0F382C), blurRadius: 10, offset: Offset(0, 4)),
  ];

  static const button = [
    BoxShadow(color: Color(0x400F382C), blurRadius: 16, offset: Offset(0, 8)),
  ];

  static const hero = [
    BoxShadow(color: Color(0x3B0F382C), blurRadius: 26, offset: Offset(0, 14)),
  ];

  static const nav = [
    BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, -4)),
  ];
}

class AppTheme {
  static ThemeData get light {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.forestGreen,
        primary: AppColors.forestGreen,
        secondary: AppColors.mintGreen,
        surface: AppColors.background,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.forestGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.divider)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.forestGreen, width: 2)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.forestGreen,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? AppColors.mintAccent : null,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.forestGreen,
        foregroundColor: Colors.white,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.forestGreen),
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }

  static ThemeData get dark {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.mintGreen,
        brightness: Brightness.dark,
        primary: AppColors.mintGreen,
        secondary: AppColors.forestGreen,
        surface: AppColors.darkBackground,
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        backgroundColor: AppColors.darkBackground,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.mintGreen,
          foregroundColor: Colors.black,
          minimumSize: const Size(64, 52),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkCard,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.darkDivider)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.mintGreen, width: 2)),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.darkDivider, thickness: 1),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: AppColors.darkTextPrimary,
        displayColor: AppColors.darkTextPrimary,
      ),
    );
  }
}

String rs(double amount) {
  final s = amount.toStringAsFixed(0);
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
