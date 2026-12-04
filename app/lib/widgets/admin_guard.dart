import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../providers/order_provider.dart';
import 'ui_kit.dart';

/// Admin screens check this first, so other roles cannot use them even if they reach the route.
bool canUseAdmin(BuildContext context) =>
    context.watch<OrderProvider?>()?.loggedInStaff?.isAdmin == true;

class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.screenPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline,
                    size: 40, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(height: 12),
                Text('Access nahi hai', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 8),
                const Text('This screen is for managers and owners.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 20),
                PrimaryButton(
                    label: 'Go back',
                    onPressed: () => Navigator.of(context).maybePop()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
