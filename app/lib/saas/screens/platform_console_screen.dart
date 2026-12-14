import 'package:flutter/material.dart';

import '../../widgets/ui_kit.dart';
import '../saas_models.dart';
import '../saas_service.dart';
import '../saas_session.dart';
import '../saas_ui.dart';

/// The platform owner's panel: every restaurant, its status, plan and access.
class PlatformConsoleScreen extends StatefulWidget {
  const PlatformConsoleScreen({super.key, required this.service, required this.email});

  final SaasService service;
  final String email;

  @override
  State<PlatformConsoleScreen> createState() => _PlatformConsoleScreenState();
}

enum _Filter { all, pending, active, expiring, expired, suspended, rejected }

class _PlatformConsoleScreenState extends State<PlatformConsoleScreen> {
  _Filter _filter = _Filter.all;
  String _query = '';
  late final Stream<List<Tenant>> _tenants = widget.service.watchAllTenants();

  static const _labels = ['All', 'Pending', 'Active', 'Expiring soon', 'Expired', 'Suspended', 'Rejected'];

  bool _expiringSoon(Tenant t, DateTime now) {
    final days = t.daysLeftAt(now);
    return t.accessAt(now) == TenantAccess.active && days != null && days <= 7;
  }

  bool _matches(Tenant t, DateTime now) {
    final a = t.accessAt(now);
    final byFilter = switch (_filter) {
      _Filter.all => true,
      _Filter.pending => a == TenantAccess.pending,
      _Filter.active => a == TenantAccess.active,
      _Filter.expiring => _expiringSoon(t, now),
      _Filter.expired => a == TenantAccess.expired,
      _Filter.suspended => a == TenantAccess.suspended,
      _Filter.rejected => a == TenantAccess.rejected,
    };
    if (!byFilter) return false;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [t.name, t.id, t.ownerEmail, t.ownerName, t.city, t.phone].any((f) => f.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Tenant>>(
      stream: _tenants,
      builder: (context, snap) {
        final now = widget.service.now();
        final all = snap.data;
        final count = <TenantAccess, int>{};
        var expiring = 0;
        var monthly = 0;
        for (final t in all ?? const <Tenant>[]) {
          final a = t.accessAt(now);
          count[a] = (count[a] ?? 0) + 1;
          if (_expiringSoon(t, now)) expiring++;
          if (a == TenantAccess.active) monthly += t.plan.monthlyPrice;
        }
        final shown = [for (final t in all ?? const <Tenant>[]) if (_matches(t, now)) t];
        return SaasPage(
          title: 'PunchIt Platform',
          subtitle: 'Signed in as ${widget.email}',
          showBack: false,
          maxWidth: 900,
          actions: TextButton(onPressed: widget.service.signOut, child: const Text('Sign out')),
          children: [
            if (snap.hasError)
              NoteBanner(text: 'Could not load restaurants: ${snap.error}', type: NoteType.error)
            else if (all == null)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else ...[
              LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth > 640 ? 3 : 2;
                final tiles = [
                  StatTile(label: 'Restaurants', value: '${all.length}'),
                  StatTile(label: 'Active', value: '${count[TenantAccess.active] ?? 0}'),
                  StatTile(label: 'Waiting for approval', value: '${count[TenantAccess.pending] ?? 0}'),
                  StatTile(label: 'Ending in 7 days', value: '$expiring'),
                  StatTile(
                      label: 'Expired or suspended',
                      value: '${(count[TenantAccess.expired] ?? 0) + (count[TenantAccess.suspended] ?? 0)}'),
                  StatTile(label: 'Monthly plan value', value: 'Rs $monthly'),
                ];
                final width = (box.maxWidth - 8 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final t in tiles) SizedBox(width: width, child: t)],
                );
              }),
              const SizedBox(height: 16),
              TextField(
                key: const ValueKey('platform-search'),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Search name, code, owner e-mail or city',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
              const SizedBox(height: 12),
              PillScroller(
                options: _labels,
                selectedIndex: _filter.index,
                onChanged: (i) => setState(() => _filter = _Filter.values[i]),
              ),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('No restaurants here.'))
              else
                for (final t in shown)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InfoCard(
                      key: ValueKey('tenant-${t.id}'),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => TenantDetailScreen(service: widget.service, tenantId: t.id)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                              AccessBadge(t.accessAt(now)),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${t.id} · ${t.city} · ${t.ownerEmail}',
                            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                          Text(
                            '${t.plan.name} · ${t.accessUntil == null ? 'joined ${formatDay(t.createdAt)}' : 'until ${formatDay(t.accessUntil)}'}',
                            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ],
        );
      },
    );
  }
}

/// One restaurant: details, usage, actions and history.
class TenantDetailScreen extends StatefulWidget {
  const TenantDetailScreen({super.key, required this.service, required this.tenantId});

  final SaasService service;
  final String tenantId;

  @override
  State<TenantDetailScreen> createState() => _TenantDetailScreenState();
}

class _TenantDetailScreenState extends State<TenantDetailScreen> {
  late final Stream<Tenant?> _tenant = widget.service.watchTenant(widget.tenantId);
  late final Stream<List<TenantEvent>> _events = widget.service.watchEvents(widget.tenantId);
  late final Stream<String> _notes = widget.service.watchNotes(widget.tenantId);
  bool _busy = false;

  Future<void> _run(Future<void> Function() op, String done) async {
    setState(() => _busy = true);
    try {
      await op();
      if (mounted) showMessage(context, done);
    } on SaasException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _actions(Tenant t, TenantAccess a) {
    final s = widget.service;
    Widget button(String label, VoidCallback onTap, {bool primary = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: primary
              ? PrimaryButton(label: label, onPressed: _busy ? null : onTap)
              : SecondaryButton(label: label, onPressed: _busy ? null : onTap),
        );
    Future<void> withReason(String title, String confirm, Future<void> Function(String) op, String done) async {
      final reason = await askText(context, title: title, label: 'Reason (shown to the owner)', confirm: confirm, maxLines: 3);
      if (reason != null) await _run(() => op(reason), done);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (a == TenantAccess.pending) ...[
          button('Approve · start ${Plan.trialLength.inDays}-day trial', () => _run(() => s.approve(t.id), 'Approved.'),
              primary: true),
          button('Reject', () => withReason('Reject ${t.name}?', 'Reject', (r) => s.reject(t.id, r), 'Rejected.')),
        ],
        if (a == TenantAccess.active || a == TenantAccess.expired) ...[
          button('Extend 30 days', () => _run(() => s.extendAccess(t, 30), 'Extended by 30 days.'), primary: true),
          button('Extend 1 year', () => _run(() => s.extendAccess(t, 365), 'Extended by 1 year.')),
          button('Change plan', () => _pickPlan(t)),
          button('Suspend', () => withReason('Suspend ${t.name}?', 'Suspend', (r) => s.suspend(t.id, r), 'Suspended.')),
        ],
        if (a == TenantAccess.suspended || a == TenantAccess.rejected)
          button(a == TenantAccess.rejected ? 'Approve after all' : 'Reactivate',
              () => _run(() => a == TenantAccess.rejected ? s.approve(t.id) : s.reactivate(t.id), 'Restaurant is active.'),
              primary: true),
      ],
    );
  }

  Future<void> _pickPlan(Tenant t) async {
    final plan = await showDialog<Plan>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Plan'),
        children: [
          for (final p in Plan.all)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, p),
              child: Text('${p.name}${p == t.plan ? ' (current)' : ''} · ${p.summary}'
                  '${p.monthlyPrice > 0 ? ' · Rs ${p.monthlyPrice}/month' : ''}'),
            ),
        ],
      ),
    );
    if (plan != null && plan != t.plan) await _run(() => widget.service.setPlan(t.id, plan), 'Plan set to ${plan.name}.');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Tenant?>(
      stream: _tenant,
      builder: (context, snap) {
        final t = snap.data;
        if (t == null) {
          return const SaasPage(title: 'Restaurant', children: [Center(child: CircularProgressIndicator())]);
        }
        final now = widget.service.now();
        final a = t.accessAt(now);
        final days = t.daysLeftAt(now);
        final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
        return SaasPage(
          title: t.name,
          subtitle: 'Restaurant code ${t.id}',
          maxWidth: 700,
          children: [
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [Text('Account', style: Theme.of(context).textTheme.titleSmall), AccessBadge(a)],
                  ),
                  const SizedBox(height: 8),
                  DetailRow('Owner', t.ownerName),
                  DetailRow('E-mail', t.ownerEmail),
                  DetailRow('Phone', t.phone),
                  DetailRow('City', t.city),
                  DetailRow('Registered', formatDay(t.createdAt)),
                  DetailRow('Approved', formatDay(t.approvedAt)),
                  DetailRow('Plan', '${t.plan.name} · ${t.plan.summary}'),
                  DetailRow('Access until', '${formatDay(t.accessUntil)}${days == null ? '' : ' · $days days left'}'),
                  if (t.statusReason.isNotEmpty) DetailRow('Reason', t.statusReason),
                ],
              ),
            ),
            const SizedBox(height: 12),
            InfoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Usage', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  DetailRow('Staff accounts', '${t.usage.staff}'),
                  DetailRow('Linked devices', '${t.usage.devices} of ${t.plan.maxDevices}'),
                  DetailRow('Orders this month', '${t.usage.ordersThisMonth}'),
                  DetailRow('Last active', t.usage.lastActiveAt == null ? 'Never' : formatDay(t.usage.lastActiveAt)),
                  Text('The restaurant\'s menu, orders and sales stay private to it.',
                      style: TextStyle(fontSize: 12, color: secondary)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _actions(t, a),
            const SizedBox(height: 8),
            StreamBuilder<String>(
              stream: _notes,
              builder: (context, n) => InfoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text('Private notes', style: Theme.of(context).textTheme.titleSmall)),
                      TextButton(
                        onPressed: () async {
                          final text = await askText(context,
                              title: 'Private notes',
                              label: 'Payments, contacts, reminders',
                              confirm: 'Save',
                              initial: n.data ?? '',
                              required: false,
                              maxLines: 5);
                          if (text != null) await _run(() => widget.service.setNotes(t.id, text), 'Notes saved.');
                        },
                        child: const Text('Edit'),
                      ),
                    ]),
                    Text((n.data ?? '').isEmpty ? 'No notes.' : n.data!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('History', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            StreamBuilder<List<TenantEvent>>(
              stream: _events,
              builder: (context, e) {
                final events = e.data ?? const <TenantEvent>[];
                if (events.isEmpty) return const Text('No history yet.');
                return Column(
                  children: [
                    for (final ev in events)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(ev.detail.isEmpty ? ev.action : '${ev.action} · ${ev.detail}'),
                        subtitle: Text('${formatDay(ev.at)} · ${ev.by}'),
                      ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}
