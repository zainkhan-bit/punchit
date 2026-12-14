import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';

/// Tells the repository who is signed in on this device, so managers and
/// owners can see it. Sends a heartbeat while someone stays signed in.
class PresenceReporter extends StatefulWidget {
  const PresenceReporter({super.key, required this.child});

  final Widget child;

  @override
  State<PresenceReporter> createState() => _PresenceReporterState();
}

class _PresenceReporterState extends State<PresenceReporter> with WidgetsBindingObserver {
  late final PosRepository _repository;
  late final OrderProvider _orders;
  Staff? _reported;
  Timer? _heartbeat;

  @override
  void initState() {
    super.initState();
    _repository = context.read<PosRepository>();
    _orders = context.read<OrderProvider>();
    _orders.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back to the app reports at once instead of waiting for the next beat.
    if (state == AppLifecycleState.resumed && _reported != null) {
      _repository.reportSignedIn(_reported!);
    }
  }

  void _sync() {
    final staff = _orders.loggedInStaff;
    if (staff?.id == _reported?.id) return;
    _reported = staff;
    _heartbeat?.cancel();
    _heartbeat = null;
    if (staff == null) {
      _repository.reportSignedOut();
      return;
    }
    _repository.reportSignedIn(staff);
    _heartbeat = Timer.periodic(SignedInSession.heartbeat, (_) {
      final current = _reported;
      if (current != null) _repository.reportSignedIn(current);
    });
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    _orders.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
