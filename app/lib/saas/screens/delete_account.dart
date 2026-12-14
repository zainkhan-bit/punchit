import 'package:flutter/material.dart';

import '../saas_models.dart';
import '../saas_service.dart';
import '../saas_session.dart';
import '../saas_ui.dart';

/// Asks the owner to type the restaurant code and their password, then deletes everything.
Future<void> deleteRestaurantAndAccount(BuildContext context, SaasService service, {Tenant? tenant}) async {
  final code = TextEditingController();
  final password = TextEditingController();
  String? error;
  var busy = false;
  final deleted = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final codeOk = tenant == null || code.text.trim().toUpperCase() == tenant.id;
        return AlertDialog(
          title: Text(tenant == null ? 'Delete account?' : 'Delete ${tenant.name}?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tenant == null
                    ? 'Your PunchIt owner account is deleted for good.'
                    : 'The restaurant, its menu, staff, orders, reports and linked devices, '
                        'and your owner account are deleted for good. This cannot be undone.'),
                if (tenant != null) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('delete-code'),
                    controller: code,
                    enabled: !busy,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: 'Type the restaurant code ${tenant.id}'),
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  key: const ValueKey('delete-password'),
                  controller: password,
                  enabled: !busy,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Your password'),
                  onChanged: (_) => setState(() {}),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
                foregroundColor: Theme.of(ctx).colorScheme.onError,
              ),
              onPressed: busy || !codeOk || password.text.isEmpty
                  ? null
                  : () async {
                      setState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await service.deleteRestaurantAndAccount(password: password.text);
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on SaasException catch (e) {
                        setState(() {
                          busy = false;
                          error = e.message;
                        });
                      }
                    },
              child: Text(busy ? 'Deleting…' : 'Delete for good'),
            ),
          ],
        );
      },
    ),
  );
  code.dispose();
  password.dispose();
  if (deleted == true && context.mounted) {
    showMessage(context, 'Deleted. Thank you for using ${PlatformContact.name}.');
  }
}
