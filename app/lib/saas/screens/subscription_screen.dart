import 'dart:async';

import 'package:flutter/material.dart';

import '../../widgets/ui_kit.dart';
import '../saas_models.dart';
import '../saas_session.dart';
import '../saas_ui.dart';
import 'delete_account.dart';

/// Owner only: plan, access date, restaurant details and linked staff devices.
class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key, required this.session});

  final SaasSession session;

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  String? _code;
  DateTime? _codeExpires;
  bool _busy = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_codeExpires != null && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _newCode() async {
    setState(() => _busy = true);
    try {
      final code = await widget.session.service.createLinkCode(widget.session.tenantId);
      if (!mounted) return;
      setState(() {
        _code = code;
        _codeExpires = widget.session.service.now().add(Plan.linkCodeLife);
      });
    } on SaasException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editDetails(Tenant t) async {
    final name = await askText(context, title: 'Restaurant name', label: 'Name', confirm: 'Save', initial: t.name);
    if (name == null || !mounted) return;
    final phone = await askText(context, title: 'Phone', label: 'Phone', confirm: 'Save', initial: t.phone);
    if (phone == null || !mounted) return;
    final city = await askText(context, title: 'City', label: 'City', confirm: 'Save', initial: t.city);
    if (city == null || !mounted) return;
    try {
      await widget.session.service.updateRestaurantDetails(t.id, name: name, phone: phone, city: city);
      if (mounted) showMessage(context, 'Restaurant details saved.');
    } on SaasException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final now = session.service.now();
    return ValueListenableBuilder<Tenant?>(
      valueListenable: session.tenant,
      builder: (context, tenant, _) {
        if (tenant == null) return const SaasPage(title: 'Subscription & devices', children: []);
        final access = tenant.accessAt(now);
        final days = tenant.daysLeftAt(now);
        final codeLeft = _codeExpires?.difference(now);
        final codeLive = _code != null && codeLeft != null && !codeLeft.isNegative;
        return SaasPage(
          title: 'Subscription & devices',
          subtitle: tenant.name,
          children: [
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [Text('Subscription', style: Theme.of(context).textTheme.titleSmall), AccessBadge(access)],
                  ),
                  const SizedBox(height: 8),
                  DetailRow('Plan', '${tenant.plan.name} · ${tenant.plan.summary}'),
                  if (tenant.plan.monthlyPrice > 0) DetailRow('Price', 'Rs ${tenant.plan.monthlyPrice} per month'),
                  DetailRow('Access until', formatDay(tenant.accessUntil)),
                  if (days != null) DetailRow('Days left', '$days'),
                  DetailRow('Restaurant code', tenant.id),
                ],
              ),
            ),
            if (days != null && days <= 7) ...[
              const SizedBox(height: 12),
              NoteBanner(
                text: 'Access ends in $days days. Contact ${PlatformContact.name} (${PlatformContact.email}) to renew.',
                type: NoteType.warning,
              ),
            ],
            const SizedBox(height: 16),
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Restaurant details', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  DetailRow('Name', tenant.name),
                  DetailRow('Owner', '${tenant.ownerName} · ${tenant.ownerEmail}'),
                  DetailRow('Phone', tenant.phone),
                  DetailRow('City', tenant.city),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(onPressed: () => _editDetails(tenant), child: const Text('Edit details')),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Staff devices', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Each phone or tablet your staff use must be linked once. '
              'The ${tenant.plan.name} plan allows ${tenant.plan.maxDevices}.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<LinkedDevice>>(
              stream: session.service.watchDevices(session.tenantId),
              builder: (context, snap) {
                final devices = snap.data;
                if (devices == null) return const Text('Loading…');
                if (devices.isEmpty) return const Text('No devices linked yet.');
                return Column(
                  children: [
                    for (final d in devices)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: ListRowCard(
                          title: d.name,
                          subtitle: 'Linked ${formatDay(d.linkedAt)}',
                          trailing: IconButton(
                            tooltip: 'Remove ${d.name}',
                            icon: const Icon(Icons.link_off),
                            onPressed: () async {
                              if (!await confirmAction(context,
                                  title: 'Remove ${d.name}?',
                                  message: 'Staff on this device are signed out and it needs a new link code.',
                                  confirm: 'Remove')) {
                                return;
                              }
                              try {
                                await session.service.removeDevice(session.tenantId, d.uid);
                              } on SaasException catch (e) {
                                if (context.mounted) showMessage(context, e.message);
                              }
                            },
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            if (codeLive)
              InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('On the staff device: Link this device, then enter'),
                    const SizedBox(height: 8),
                    DetailRow('Restaurant code', tenant.id),
                    const SizedBox(height: 4),
                    const Text('Link code', style: TextStyle(fontSize: 13)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: SelectableText(
                        _code!,
                        key: const ValueKey('link-code-value'),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 6),
                      ),
                    ),
                    Text('Valid for ${codeLeft.inMinutes}:${(codeLeft.inSeconds % 60).toString().padLeft(2, '0')} · works once'),
                  ],
                ),
              )
            else
              PrimaryButton(label: 'Link a device', loading: _busy, onPressed: access == TenantAccess.active ? _newCode : null),
            const SizedBox(height: 32),
            Text('Danger zone', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const ValueKey('delete-restaurant'),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              icon: const Icon(Icons.delete_forever_outlined),
              label: const Text('Delete restaurant and account'),
              onPressed: () => deleteRestaurantAndAccount(context, session.service, tenant: tenant),
            ),
          ],
        );
      },
    );
  }
}
