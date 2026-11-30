import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/order_provider.dart';

Future<bool> confirmSignOut(BuildContext context) async {
  final hasDraft = context.read<OrderProvider?>()?.hasUnsentOrder ?? false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      return AlertDialog(
        scrollable: true,
        title: const Text('Sign out karna hai?'),
        content: Text(
          hasDraft
              ? 'Signing out will discard your unsent order.'
              : 'Agla banda apni Employee ID aur PIN se login karega.',
        ),
        actions: [
          TextButton(
            autofocus: hasDraft,
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(hasDraft ? 'Keep draft' : 'Nahi'),
          ),
          FilledButton(
            style: hasDraft
                ? FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(hasDraft ? 'Discard and sign out' : 'Haan, sign out'),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}
