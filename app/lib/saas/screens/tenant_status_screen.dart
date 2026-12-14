import 'package:flutter/material.dart';

import '../../widgets/ui_kit.dart';
import '../saas_models.dart';
import '../saas_session.dart';
import '../saas_service.dart';
import '../saas_ui.dart';
import 'delete_account.dart';

/// Shown instead of the app while a restaurant is pending, expired, suspended or rejected.
class TenantStatusScreen extends StatelessWidget {
  const TenantStatusScreen({
    super.key,
    this.service,
    required this.tenant,
    required this.access,
    required this.isOwner,
    required this.onLeave,
  });

  /// For the owner's delete option.
  final SaasService? service;
  final Tenant tenant;
  final TenantAccess access;
  final bool isOwner;
  final Future<void> Function() onLeave;

  @override
  Widget build(BuildContext context) {
    final (title, message, type) = switch (access) {
      TenantAccess.pending => (
          'Waiting for approval',
          '${PlatformContact.name} is reviewing ${tenant.name}. This screen opens the app by itself once it is approved.',
          NoteType.info,
        ),
      TenantAccess.expired => (
          'Subscription ended',
          'Access for ${tenant.name} ended on ${formatDay(tenant.accessUntil)}. '
              '${isOwner ? 'Contact ${PlatformContact.name} to renew.' : 'Ask the owner to renew the subscription.'} '
              'Your menu, staff and orders are kept.',
          NoteType.warning,
        ),
      TenantAccess.suspended => (
          'Restaurant suspended',
          '${tenant.statusReason.isEmpty ? 'Access is paused.' : tenant.statusReason} '
              '${isOwner ? 'Contact ${PlatformContact.name} for help.' : 'Ask the owner for help.'}',
          NoteType.error,
        ),
      TenantAccess.rejected => (
          'Registration not approved',
          tenant.statusReason.isEmpty
              ? 'Contact ${PlatformContact.name} for details.'
              : '${tenant.statusReason} Contact ${PlatformContact.name} for details.',
          NoteType.error,
        ),
      TenantAccess.active => ('Active', '', NoteType.success),
    };
    return SaasPage(
      title: title,
      subtitle: tenant.name,
      showBack: false,
      children: [
        NoteBanner(text: message, type: type),
        const SizedBox(height: 16),
        InfoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DetailRow('Restaurant', tenant.name),
              DetailRow('Restaurant code', tenant.id),
              DetailRow('Status', accessLabel(access)),
              DetailRow('Plan', tenant.plan.name),
              if (tenant.accessUntil != null) DetailRow('Access until', formatDay(tenant.accessUntil)),
              if (isOwner) DetailRow('Support', PlatformContact.email),
            ],
          ),
        ),
        const SizedBox(height: 20),
        SecondaryButton(
          label: isOwner ? 'Sign out' : 'Unlink this device',
          onPressed: () async {
            if (!isOwner &&
                !await confirmAction(context,
                    title: 'Unlink this device?',
                    message: 'Staff will not be able to sign in here until the owner links it again.',
                    confirm: 'Unlink')) {
              return;
            }
            await onLeave();
          },
        ),
        if (isOwner && service != null) ...[
          const SizedBox(height: 16),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => deleteRestaurantAndAccount(context, service!, tenant: tenant),
            child: const Text('Delete restaurant and account'),
          ),
        ],
      ],
    );
  }
}
