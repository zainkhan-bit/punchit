import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'saas_models.dart';
import 'saas_session.dart';

/// A centred, scrolling page for the account and platform screens.
class SaasPage extends StatelessWidget {
  const SaasPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.showBack = true,
    this.actions,
    this.maxWidth = 520,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final bool showBack;
  final Widget? actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Column(
              children: [
                ScreenHeader(
                  title: title,
                  subtitle: subtitle,
                  showBack: showBack && Navigator.canPop(context),
                  trailing: actions ?? const SizedBox.shrink(),
                ),
                Expanded(
                  child: ListView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                        AppDimensions.screenPadding, 0, AppDimensions.screenPadding, 32),
                    children: children,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Coloured label for a restaurant's access.
class AccessBadge extends StatelessWidget {
  const AccessBadge(this.access, {super.key});

  final TenantAccess access;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = switch (access) {
      TenantAccess.active => dark ? AppColors.darkSuccess : AppColors.lightSuccess,
      TenantAccess.pending => dark ? AppColors.darkWarning : AppColors.lightWarning,
      _ => dark ? AppColors.darkError : AppColors.lightError,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: colors.background, borderRadius: BorderRadius.circular(999)),
      child: Text(
        accessLabel(access),
        style: TextStyle(
            fontFamily: 'Inter', fontSize: 12, fontWeight: FontWeight.w600, color: colors.foreground),
      ),
    );
  }
}

/// A label and value on one line, for detail cards.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 130, child: Text(label, style: TextStyle(fontSize: 13, color: secondary))),
          Expanded(child: SelectableText(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  required String confirm,
  String initial = '',
  bool required = true,
  int maxLines = 1,
}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: required && ctrl.text.trim().isEmpty ? null : () => Navigator.pop(ctx, ctrl.text),
            child: Text(confirm),
          ),
        ],
      ),
    ),
  );
}

Future<bool> confirmAction(BuildContext context, {required String title, required String message, required String confirm}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
      ],
    ),
  );
  return ok == true;
}

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
