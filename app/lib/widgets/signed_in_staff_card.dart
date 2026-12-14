import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import 'ui_kit.dart';

/// Who is signed in right now, on which device. For managers and owners.
class SignedInStaffCard extends StatefulWidget {
  const SignedInStaffCard({super.key, this.clock});

  /// For tests; the device clock otherwise.
  final DateTime Function()? clock;

  @override
  State<SignedInStaffCard> createState() => _SignedInStaffCardState();
}

class _SignedInStaffCardState extends State<SignedInStaffCard> {
  late final PosRepository _repository;
  List<SignedInSession>? _sessions;
  Timer? _refresh;
  int _revision = 0;

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _repository = context.read<PosRepository>();
    _repository.presenceChanges.addListener(_load);
    // A device that stops reporting must drop off even when nothing else changes.
    _refresh = Timer.periodic(const Duration(seconds: 30), (_) => _load());
    _load();
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _repository.presenceChanges.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final revision = ++_revision;
    try {
      final sessions = await _repository.getSignedInStaff();
      if (!mounted || revision != _revision) return;
      setState(() => _sessions = sessions);
    } catch (_) {
      // Keep the last list; the next refresh tries again.
    }
  }

  static String _ago(Duration d) {
    if (d.inSeconds < 90) return 'active now';
    if (d.inMinutes < 60) return 'seen ${d.inMinutes} min ago';
    return 'seen ${d.inHours} h ago';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final secondary = dark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final sessions = _sessions;
    final now = _now();

    return InfoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Signed in now', style: theme.textTheme.titleSmall)),
              if (sessions != null)
                Text(
                  sessions.length == 1 ? '1 device' : '${sessions.length} devices',
                  style: TextStyle(fontSize: 12, color: secondary),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (sessions == null)
            Text('Loading…', style: TextStyle(color: secondary))
          else if (sessions.isEmpty)
            Text('Nobody is signed in.', style: TextStyle(color: secondary))
          else
            for (final s in sessions)
              Padding(
                key: ValueKey('signed-in-${s.session}'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 10,
                      color: now.difference(s.lastSeen).inSeconds < 90 ? AppColors.free : AppColors.billed,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.session == _repository.sessionId ? '${s.staffName} (this device)' : s.staffName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${StaffRoles.label(s.role)} · ${s.employeeCode} · '
                            'since ${TimeOfDay.fromDateTime(s.signedInAt).format(context)}',
                            style: TextStyle(fontSize: 12, color: secondary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(_ago(now.difference(s.lastSeen)), style: TextStyle(fontSize: 12, color: secondary)),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
