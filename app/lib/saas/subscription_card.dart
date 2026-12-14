import 'package:flutter/material.dart';

import '../models/models.dart';
import '../widgets/ui_kit.dart';
import 'saas_models.dart';
import 'saas_session.dart';
import 'screens/subscription_screen.dart';

/// On the manager home, for the owner: plan, days left and a way to manage devices.
/// Shows nothing in demo mode or for managers.
class SubscriptionCard extends StatelessWidget {
  const SubscriptionCard({super.key, required this.staff});

  final Staff? staff;

  @override
  Widget build(BuildContext context) {
    final session = SaasSession.of(context);
    if (session == null || staff?.role != StaffRoles.owner) return const SizedBox.shrink();
    return ValueListenableBuilder<Tenant?>(
      valueListenable: session.tenant,
      builder: (context, tenant, _) {
        if (tenant == null) return const SizedBox.shrink();
        final days = tenant.daysLeftAt(session.service.now());
        final ending = days != null && days <= 7;
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ending) ...[
                NoteBanner(
                  text: 'PunchIt access ends in $days ${days == 1 ? 'day' : 'days'}. '
                      'Contact ${PlatformContact.name} (${PlatformContact.email}) to renew.',
                  type: NoteType.warning,
                ),
                const SizedBox(height: 8),
              ],
              ListRowCard(
                key: const ValueKey('subscription-card'),
                title: 'Subscription & devices',
                subtitle: '${tenant.plan.name} plan · until ${formatDay(tenant.accessUntil)} · code ${tenant.id}',
                onTap: () => openSubscription(context),
              ),
            ],
          ),
        );
      },
    );
  }
}

void openSubscription(BuildContext context) {
  final session = SaasSession.of(context);
  if (session == null) return;
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SubscriptionScreen(session: session)));
}
