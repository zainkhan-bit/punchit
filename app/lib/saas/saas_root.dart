import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/firestore_pos_repository.dart';
import '../data/pos_repository.dart';
import '../main.dart' show PunchItApp;
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../screens/login_screen.dart';
import '../widgets/branding.dart';
import '../widgets/presence_reporter.dart';
import '../widgets/ui_kit.dart';
import 'saas_models.dart';
import 'saas_service.dart';
import 'saas_session.dart';
import 'screens/create_restaurant_screen.dart';
import 'screens/platform_console_screen.dart';
import 'screens/tenant_status_screen.dart';
import 'screens/welcome_screen.dart';

/// The app as a multi-restaurant service: picks the screens for whoever is signed in.
class SaasRoot extends StatefulWidget {
  const SaasRoot({super.key, required this.service});

  final SaasService service;

  @override
  State<SaasRoot> createState() => _SaasRootState();
}

class _SaasRootState extends State<SaasRoot> {
  late Future<SaasAccount> _account;
  StreamSubscription<void>? _authChanges;

  @override
  void initState() {
    super.initState();
    _account = _lookUp();
    _authChanges = widget.service.auth.changes.skip(1).listen((_) => _reload());
  }

  @override
  void dispose() {
    _authChanges?.cancel();
    super.dispose();
  }

  Future<SaasAccount> _lookUp() async {
    await widget.service.auth.restore();
    return widget.service.currentAccount();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _account = _lookUp();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SaasAccount>(
      future: _account,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const PunchItApp(home: _Splash());
        if (snap.hasError) {
          return PunchItApp(
            home: _Problem(
              message: snap.error is SaasException ? '${snap.error}' : 'Could not reach PunchIt. Check the connection.',
              onRetry: _reload,
              onSignOut: widget.service.signOut,
            ),
          );
        }
        final service = widget.service;
        return switch (snap.data!) {
          SignedOut() => PunchItApp(home: WelcomeScreen(service: service, onChanged: _reload)),
          UnlinkedDevice(:final wasRemoved) =>
            PunchItApp(home: WelcomeScreen(service: service, onChanged: _reload, deviceWasRemoved: wasRemoved)),
          PlatformAdmin(:final email) => PunchItApp(home: PlatformConsoleScreen(service: service, email: email)),
          RestaurantOwner(:final email, tenantId: null) =>
            PunchItApp(home: CreateRestaurantScreen(service: service, email: email, onCreated: _reload)),
          RestaurantOwner(tenantId: final String id) =>
            TenantGate(key: ValueKey('owner-$id'), service: service, tenantId: id, isOwner: true, onLeft: _reload),
          LinkedStaffDevice(:final tenantId) =>
            TenantGate(key: ValueKey('device-$tenantId'), service: service, tenantId: tenantId, isOwner: false, onLeft: _reload),
        };
      },
    );
  }
}

/// Opens the restaurant's workspace while its access is on; otherwise shows why not.
class TenantGate extends StatefulWidget {
  const TenantGate({
    super.key,
    required this.service,
    required this.tenantId,
    required this.isOwner,
    required this.onLeft,
  });

  final SaasService service;
  final String tenantId;
  final bool isOwner;
  final VoidCallback onLeft;

  @override
  State<TenantGate> createState() => _TenantGateState();
}

class _TenantGateState extends State<TenantGate> {
  final ValueNotifier<Tenant?> _tenant = ValueNotifier<Tenant?>(null);
  StreamSubscription<Tenant?>? _sub;
  Timer? _clock;
  Object? _error;
  late final SaasSession _session = SaasSession(
    service: widget.service,
    tenantId: widget.tenantId,
    isOwner: widget.isOwner,
    tenant: _tenant,
  );

  @override
  void initState() {
    super.initState();
    _sub = widget.service.watchTenant(widget.tenantId).listen(
      (t) => setState(() {
        _tenant.value = t;
        _error = null;
      }),
      onError: (Object e) => setState(() => _error = e),
    );
    // Access can end while the app is open; look at the date again every minute.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _sub?.cancel();
    _clock?.cancel();
    _tenant.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    await _session.leave();
    widget.onLeft();
  }

  @override
  Widget build(BuildContext context) {
    final tenant = _tenant.value;
    if (tenant == null) {
      if (_error != null) {
        return PunchItApp(
          home: _Problem(
            message: 'This device has no access to the restaurant any more.',
            onRetry: widget.onLeft,
            onSignOut: _leave,
          ),
        );
      }
      return const PunchItApp(home: _Splash());
    }
    final access = tenant.accessAt(widget.service.now());
    if (access != TenantAccess.active) {
      return PunchItApp(
        home: TenantStatusScreen(
            service: widget.service, tenant: tenant, access: access, isOwner: widget.isOwner, onLeave: _leave),
      );
    }
    return Provider<SaasSession?>.value(
      value: _session,
      child: WorkspaceHost(session: _session),
    );
  }
}

/// The restaurant's own app (menu, orders, kitchen, reports) on its workspace.
class WorkspaceHost extends StatefulWidget {
  const WorkspaceHost({super.key, required this.session});

  final SaasSession session;

  @override
  State<WorkspaceHost> createState() => _WorkspaceHostState();
}

class _WorkspaceHostState extends State<WorkspaceHost> {
  late final FirestorePosRepository _repo = widget.session.service.openWorkspace(widget.session.tenantId);
  late Future<void> _started = _repo.start().timeout(const Duration(seconds: 15));
  Timer? _usageTimer;

  @override
  void initState() {
    super.initState();
    _started.then((_) {
      _reportUsage();
      _usageTimer = Timer.periodic(const Duration(minutes: 15), (_) => _reportUsage());
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _usageTimer?.cancel();
    _repo.dispose();
    super.dispose();
  }

  Future<void> _reportUsage() async {
    try {
      final session = widget.session;
      final now = session.service.now();
      final staff = await _repo.getAllStaff();
      final orders = await _repo.getOrders();
      final monthStart = DateTime(now.year, now.month);
      final devices = session.isOwner
          ? (await session.service.watchDevices(session.tenantId).first).length
          : session.tenant.value?.usage.devices ?? 0;
      await session.service.reportUsage(
        session.tenantId,
        TenantUsage(
          staff: staff.where((s) => s.isActive).length,
          devices: devices,
          ordersThisMonth: orders.where((o) => !o.createdAt.isBefore(monthStart)).length,
          lastActiveAt: now,
        ),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Usage report skipped: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _started,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const PunchItApp(home: _Splash());
        if (snap.hasError) {
          return PunchItApp(
            home: _Problem(
              message: 'Could not open ${widget.session.tenant.value?.name ?? 'the restaurant'}. Check the connection.',
              onRetry: () => setState(() {
                _started = _repo.start().timeout(const Duration(seconds: 15));
              }),
              onSignOut: widget.session.leave,
            ),
          );
        }
        return MultiProvider(
          providers: [
            Provider<PosRepository>.value(value: _repo),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
          ],
          child: const PresenceReporter(child: PunchItApp(home: LoginScreen())),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppLogo(size: 96),
              SizedBox(height: 24),
              CircularProgressIndicator(semanticsLabel: 'Loading PunchIt'),
            ],
          ),
        ),
      );
}

class _Problem extends StatelessWidget {
  const _Problem({required this.message, required this.onRetry, required this.onSignOut});

  final String message;
  final VoidCallback onRetry;
  final Future<void> Function() onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AppLogo(size: 72),
                    const SizedBox(height: 16),
                    NoteBanner(text: message, type: NoteType.warning),
                    const SizedBox(height: 16),
                    PrimaryButton(label: 'Try again', onPressed: onRetry),
                    const SizedBox(height: 8),
                    SecondaryButton(label: 'Sign out', onPressed: () => onSignOut()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Owner account on this phone: signs in as the restaurant's owner staff member without a PIN.
Future<Staff?> ownerStaff(PosRepository repo) async {
  final staff = await repo.getAllStaff();
  for (final s in staff) {
    if (s.isActive && s.role == StaffRoles.owner) return s;
  }
  return null;
}
