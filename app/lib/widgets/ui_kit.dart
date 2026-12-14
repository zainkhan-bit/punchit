import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../core/layout.dart';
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
    final scheme = Theme.of(context).colorScheme;
    final compact = isCompact(context);
    final target = BoxConstraints(
      minWidth: compact ? 40 : AppDimensions.minTouchTarget,
      minHeight: compact ? 40 : AppDimensions.minTouchTarget,
    );

    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(AppDimensions.screenPadding, 2, AppDimensions.screenPadding, 6)
          : const EdgeInsets.fromLTRB(AppDimensions.screenPadding, 12, AppDimensions.screenPadding, 16),
      child: Row(
        children: [
          if (hasDrawer && (showDrawer || !showBack)) ...[
            IconButton(
              constraints: target,
              tooltip: 'Open menu',
              icon: Icon(Icons.menu, color: scheme.primary),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: 4),
          ] else if (showBack) ...[
            IconButton(
              constraints: target,
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: Icon(Icons.chevron_left, color: scheme.onSurface),
              onPressed: onBack ?? () => Navigator.maybePop(context),
            ),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: compact ? 1 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: TextStyle(fontSize: compact ? 18 : 22, fontWeight: FontWeight.bold, color: scheme.onSurface),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            trailing!,
          ] else ...[
            IconButton(
              constraints: target,
              tooltip: 'User profile',
              icon: Icon(Icons.account_circle_outlined, size: compact ? 24 : 28, color: scheme.primary),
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
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          minimumSize: Size(0, isCompact(context) ? 42 : 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w700),
        ),
        onPressed: loading ? null : onPressed,
        child: loading
            ? Semantics(
                liveRegion: true,
                label: label,
                child: SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            : Text(label, textAlign: TextAlign.center),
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
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, isCompact(context) ? 42 : 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          foregroundColor: scheme.primary,
          backgroundColor: scheme.surface,
          textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
        ),
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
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
    final scheme = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(AppDimensions.cardRadius));
    // Default padding shrinks on short screens; custom padding is kept.
    final padding = isCompact(context) && this.padding == const EdgeInsets.all(14)
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : this.padding;

    final card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Material(
        color: color ?? scheme.surface,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: onTap == null ? 0 : AppDimensions.minTouchTarget,
            ),
            child: Padding(padding: padding, child: child),
          ),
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
    final style = TextStyle(fontSize: isCompact(context) ? 18 : 22, fontWeight: FontWeight.bold);

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: textSecondary)),
          SizedBox(height: isCompact(context) ? 2 : 6),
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
    final scheme = Theme.of(context).colorScheme;
    const radius = BorderRadius.all(Radius.circular(999));
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 150);

    return Semantics(
      selected: selected,
      child: AnimatedContainer(
        duration: duration,
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: selected ? scheme.primary : scheme.surface,
          borderRadius: radius,
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Container(
              constraints: BoxConstraints(
                minWidth: isCompact(context) ? 36 : AppDimensions.minTouchTarget,
                minHeight: isCompact(context) ? 36 : AppDimensions.minTouchTarget,
              ),
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: isCompact(context) ? 4 : 8),
              child: Center(
                widthFactor: 1,
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                  ),
                  child: Text(label, textAlign: TextAlign.center),
                ),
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Pill(
              label: options[i],
              selected: i == selectedIndex,
              onTap: () => onChanged(i),
            ),
          ],
        ],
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
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final colors = switch (type) {
      NoteType.success => isDark ? AppColors.darkSuccess : AppColors.lightSuccess,
      NoteType.warning => isDark ? AppColors.darkWarning : AppColors.lightWarning,
      NoteType.error => isDark ? AppColors.darkError : AppColors.lightError,
      NoteType.info => (
          foreground: scheme.onPrimaryContainer,
          background: scheme.primaryContainer,
        ),
    };

    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(AppDimensions.cardRadius),
          border: Border.all(color: colors.foreground.withValues(alpha: 0.3)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: colors.foreground,
          ),
        ),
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
    return TextFormField(
      controller: controller,
      initialValue: initialValue,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      obscureText: obscureText,
      maxLength: maxLength,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: hint,
        counterText: '',
        suffixIcon: suffix,
        suffixIconConstraints: const BoxConstraints(
          minWidth: AppDimensions.minTouchTarget,
          minHeight: AppDimensions.minTouchTarget,
        ),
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
  NavItem(Icons.history, 'History'),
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
    final scheme = Theme.of(context).colorScheme;
    if (isCompact(context)) return _compact(context, scheme);

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: NavigationBar(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 150),
        height: 68,
        selectedIndex: currentIndex,
        onDestinationSelected: onTap,
        destinations: [
          for (final item in items)
            NavigationDestination(icon: Icon(item.icon), label: item.label),
        ],
      ),
    );
  }

  /// A phone on its side has little height: one slim row, icon and label side by side.
  Widget _compact(BuildContext context, ColorScheme scheme) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              for (final (i, item) in items.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == currentIndex,
                    button: true,
                    child: InkWell(
                      key: ValueKey('nav-${item.label}'),
                      onTap: () => onTap(i),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: i == currentIndex ? scheme.primaryContainer : null,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(item.icon, size: 20,
                                  color: i == currentIndex ? scheme.onPrimaryContainer : scheme.onSurfaceVariant),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Inter',
                                    fontSize: 13,
                                    fontWeight: i == currentIndex ? FontWeight.w700 : FontWeight.w500,
                                    color: i == currentIndex ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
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
