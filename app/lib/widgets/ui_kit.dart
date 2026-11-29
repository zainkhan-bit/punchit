import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import 'app_drawer.dart';
import 'motion.dart';

class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool showBack;
  final bool showDrawer;
  final VoidCallback? onBack;
  final Widget? trailing;

  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = true,
    this.showDrawer = false,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final hasDrawer = Scaffold.hasDrawer(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final iconColor = isDark ? AppColors.mintGreen : AppColors.forestGreen;
    final cardBg = isDark ? AppColors.darkCard : AppColors.card;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Row(
        children: [
          if (showDrawer || (hasDrawer && !showBack)) ...[
            IconButton(
              tooltip: 'Open menu',
              icon: Icon(Icons.menu, color: iconColor),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: 4),
          ] else if (showBack) ...[
            PressScale(
              scale: 0.9,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: AppShadows.soft,
                ),
                child: Material(
                  color: cardBg,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onBack ?? () => Navigator.maybePop(context),
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: Icon(Icons.chevron_left, color: textPrimary),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: textPrimary),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: textSecondary),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            trailing!,
          ] else ...[
            IconButton(
              tooltip: 'User profile',
              icon: Icon(Icons.account_circle_outlined, size: 28, color: iconColor),
              onPressed: () => showProfileModal(context),
            ),
          ],
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(14));
    final btnBg = isDark ? AppColors.mintGreen : AppColors.forestGreen;
    final btnFg = isDark ? Colors.black : Colors.white;

    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: btnBg,
              borderRadius: radius,
              boxShadow: enabled ? AppShadows.button : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: enabled ? onPressed : null,
                child: Center(
                  child: loading
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: btnFg,
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              style: TextStyle(
                                color: btnFg,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const SecondaryButton({super.key, required this.label, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(14));
    final cardBg = isDark ? AppColors.darkCard : AppColors.card;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return Semantics(
      button: true,
      enabled: enabled,
      child: PressScale(
        enabled: enabled,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: radius,
              boxShadow: AppShadows.card,
              border: Border.all(color: isDark ? AppColors.darkDivider : AppColors.divider),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radius,
                onTap: onPressed,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        maxLines: 1,
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class InfoCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;

  const InfoCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBg = isDark ? AppColors.darkCard : AppColors.card;
    const radius = BorderRadius.all(Radius.circular(16));

    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: AppShadows.card,
        border: Border.all(color: isDark ? AppColors.darkDivider : AppColors.divider),
      ),
      child: Material(
        color: color ?? defaultBg,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    return onTap == null ? card : PressScale(scale: 0.98, child: card);
  }
}

class ListRowCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  const ListRowCard({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return InfoCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                ],
              ],
            ),
          ),
          trailing ?? Icon(Icons.chevron_right, color: textSecondary),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final num? count;
  final String Function(double value)? format;

  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.count,
    this.format,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    const style = TextStyle(fontSize: 22, fontWeight: FontWeight.bold);

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: textSecondary)),
          const SizedBox(height: 6),
          if (count == null)
            Text(value, style: style)
          else
            AnimatedCount(
              value: count!.toDouble(),
              format: format ?? (v) => v.round().toString(),
              style: style,
            ),
        ],
      ),
    );
  }
}

class HeroCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? titleWidget;

  const HeroCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.titleWidget,
  });

  static const titleStyle = TextStyle(
    color: Colors.white,
    fontSize: 22,
    fontWeight: FontWeight.bold,
    height: 1.2,
  );

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(20));

    return Tilt3D(
      borderRadius: radius,
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: AppGradients.hero,
          borderRadius: radius,
          boxShadow: AppShadows.hero,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Stack(
            children: [
              const Positioned(
                right: -36,
                top: -44,
                child: _Bubble(size: 150, alpha: 0.07),
              ),
              const Positioned(
                right: 46,
                bottom: -64,
                child: _Bubble(size: 130, alpha: 0.05),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        gradient: AppGradients.badge,
                        borderRadius: BorderRadius.all(Radius.circular(12)),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x40000000),
                            blurRadius: 10,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Icon(icon, color: Colors.black),
                    ),
                    const SizedBox(height: 24),
                    titleWidget ?? Text(title, style: titleStyle),
                    const SizedBox(height: 6),
                    Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final double size;
  final double alpha;

  const _Bubble({required this.size, required this.alpha});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: alpha),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const Pill({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(999));
    const duration = Duration(milliseconds: 200);

    final selectedBg = isDark ? AppColors.mintGreen : AppColors.forestGreen;
    final unselectedBg = isDark ? AppColors.darkCard : AppColors.card;
    final selectedText = isDark ? Colors.black : Colors.white;
    final unselectedText = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? selectedBg : unselectedBg,
        borderRadius: radius,
        border: Border.all(color: selected ? selectedBg : (isDark ? AppColors.darkDivider : AppColors.divider)),
        boxShadow: selected
            ? [
                BoxShadow(color: selectedBg.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4)),
              ]
            : AppShadows.soft,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Center(
              widthFactor: 1,
              child: AnimatedDefaultTextStyle(
                duration: duration,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: selected ? selectedText : unselectedText,
                ),
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PillTabs extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const PillTabs({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Pill(
              label: options[i],
              selected: i == selectedIndex,
              onTap: () => onChanged(i),
            ),
          ),
        ],
      ],
    );
  }
}

class PillScroller extends StatelessWidget {
  final List<String> options;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const PillScroller({
    super.key,
    required this.options,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => Pill(
          label: options[i],
          selected: i == selectedIndex,
          onTap: () => onChanged(i),
        ),
      ),
    );
  }
}

enum NoteType { success, info, warning, error }

class NoteBanner extends StatelessWidget {
  final String text;
  final NoteType type;

  const NoteBanner({super.key, required this.text, this.type = NoteType.info});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final (background, foreground) = switch (type) {
      NoteType.success => isDark
          ? (const Color(0xFF133827), AppColors.mintGreen)
          : (AppColors.successBg, AppColors.green),
      NoteType.info => isDark
          ? (const Color(0xFF132A38), const Color(0xFF80D8FF))
          : (AppColors.peach, AppColors.primary),
      NoteType.warning => isDark
          ? (const Color(0xFF382B13), const Color(0xFFFFD54F))
          : (AppColors.warningBg, AppColors.warningText),
      NoteType.error => isDark
          ? (const Color(0xFF381313), const Color(0xFFFF8A80))
          : (AppColors.peach, Theme.of(context).colorScheme.error),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: foreground.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: foreground),
      ),
    );
  }
}

class SuccessCard extends StatelessWidget {
  final String title;
  final String message;

  const SuccessCard({super.key, required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF133827) : AppColors.successBg;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.mintGreen.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlipIn3D(
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppGradients.badge,
                boxShadow: [
                  BoxShadow(color: Color(0x402A7152), blurRadius: 12, offset: Offset(0, 6)),
                ],
              ),
              child: const Icon(Icons.check, color: Colors.black, size: 24),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(message, style: TextStyle(fontSize: 12, color: textSecondary)),
        ],
      ),
    );
  }
}

class LabeledField extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  const LabeledField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCard : AppColors.card;
    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        boxShadow: AppShadows.soft,
        border: Border.all(color: isDark ? AppColors.darkDivider : AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 0.6,
              color: labelColor,
            ),
          ),
          TextFormField(
            controller: controller,
            initialValue: initialValue,
            keyboardType: keyboardType,
            textCapitalization: textCapitalization,
            obscureText: obscureText,
            maxLength: maxLength,
            onChanged: onChanged,
            onFieldSubmitted: onSubmitted,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: hint,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              isDense: true,
              counterText: '',
              contentPadding: const EdgeInsets.symmetric(vertical: 6),
              suffixIcon: suffix,
              suffixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            ),
          ),
        ],
      ),
    );
  }
}

class AmountRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const AmountRow(this.label, this.value, {super.key, this.bold = false});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final style = bold
        ? const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)
        : TextStyle(fontSize: 12, color: textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class NavItem {
  final IconData icon;
  final String label;

  const NavItem(this.icon, this.label);
}

const serverNavItems = [
  NavItem(Icons.home_outlined, 'Home'),
  NavItem(Icons.receipt_long_outlined, 'Orders'),
  NavItem(Icons.table_restaurant_outlined, 'Tables'),
];

const kitchenNavItems = [
  NavItem(Icons.soup_kitchen_outlined, 'Queue'),
  NavItem(Icons.check, 'Ready'),
];

const managerNavItems = [
  NavItem(Icons.home_outlined, 'Home'),
  NavItem(Icons.menu_book_outlined, 'Menu'),
  NavItem(Icons.bar_chart, 'Reports'),
  NavItem(Icons.settings_outlined, 'Settings'),
];

class RoleBottomNav extends StatelessWidget {
  final List<NavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const RoleBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const duration = Duration(milliseconds: 220);

    final bg = isDark ? AppColors.darkCard : AppColors.card;
    final selectedIndicatorBg = isDark ? AppColors.forestGreen : AppColors.peach;
    final selectedColor = isDark ? AppColors.mintGreen : AppColors.forestGreen;
    final unselectedColor = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: AppShadows.nav,
        border: Border(top: BorderSide(color: isDark ? AppColors.darkDivider : AppColors.divider)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: duration,
                          curve: Curves.easeOut,
                          width: i == currentIndex ? 52 : 36,
                          height: 30,
                          decoration: BoxDecoration(
                            color: i == currentIndex ? selectedIndicatorBg : bg,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(
                            items[i].icon,
                            size: 22,
                            color: i == currentIndex ? selectedColor : unselectedColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        AnimatedDefaultTextStyle(
                          duration: duration,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: i == currentIndex ? FontWeight.bold : FontWeight.normal,
                            color: i == currentIndex ? selectedColor : unselectedColor,
                          ),
                          child: Text(items[i].label),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
