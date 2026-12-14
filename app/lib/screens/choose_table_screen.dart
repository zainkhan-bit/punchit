import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/motion.dart';
import '../widgets/ui_kit.dart';
import 'menu_screen.dart';

class ChooseTableScreen extends StatefulWidget {
  final bool changeOnly;

  const ChooseTableScreen({super.key, this.changeOnly = false});

  @override
  State<ChooseTableScreen> createState() => _ChooseTableScreenState();
}

class _ChooseTableScreenState extends State<ChooseTableScreen> {
  List<Hall> _halls = [];
  List<DiningTable> _tables = [];
  List<Staff> _servers = [];

  Hall? _hall;
  DiningTable? _table;
  Staff? _server;

  /// Send now and assign a table later (every table taken).
  bool _waiting = false;
  bool _loading = true;
  bool _checking = false;
  bool _loadFailed = false;
  bool _selectionExpired = false;
  int _request = 0;
  late final PosRepository _repo;

  @override
  void initState() {
    super.initState();
    final order = context.read<OrderProvider>();
    _hall = order.hall;
    _table = order.table;
    _waiting = order.waitingForTable;
    _server = order.server;
    _repo = context.read<PosRepository>();
    _repo.changes.addListener(_loadInitial);
    _loadInitial();
  }

  @override
  void dispose() {
    _repo.changes.removeListener(_loadInitial);
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final (halls, servers) = await (_repo.getHalls(), _repo.getServers()).wait;
      if (!mounted || request != _request) return;
      final hall = halls.where((hall) => hall.id == _hall?.id).firstOrNull ??
          halls.firstOrNull;
      setState(() {
        _halls = halls;
        _servers = servers;
        _server = servers.where((server) => server.id == _server?.id).firstOrNull ??
            servers.firstOrNull;
        if (hall == null) {
          _hall = null;
          _table = null;
          _tables = [];
          _loading = false;
        }
      });
      if (hall != null) await _loadTables(hall);
    } catch (_) {
      _showLoadFailure(request);
    }
  }

  Future<bool> _loadTables(Hall hall) async {
    final request = ++_request;
    setState(() {
      if (_hall?.id != hall.id) {
        _tables = [];
        _selectionExpired = _table != null &&
            !_halls.any((candidate) => candidate.id == _table?.hallId);
        _table = null;
      }
      _hall = hall;
      _loading = true;
      _loadFailed = false;
    });
    try {
      final tables = await _repo.getTables(hall.id);
      if (!mounted || request != _request) return false;
      final chosen = tables.where(
        (table) => table.id == _table?.id && table.status == TableStatus.free,
      ).firstOrNull;
      setState(() {
        _tables = tables;
        if (_table != null && chosen == null) _selectionExpired = true;
        _table = chosen;
        _loading = false;
      });
      return true;
    } catch (_) {
      _showLoadFailure(request);
      return false;
    }
  }

  void _showLoadFailure(int request) {
    if (!mounted || request != _request) return;
    setState(() {
      _loadFailed = true;
      _loading = false;
    });
  }

  Future<void> _continue() async {
    if (_waiting) {
      final server = _server;
      if (_loading || _checking || server == null) return;
      context.read<OrderProvider>().setWaitingForTable(server: server);
      _goOn();
      return;
    }
    final hall = _hall;
    final selectedTable = _table;
    final selectedServer = _server;
    if (_loading || _checking || hall == null ||
        selectedTable == null || selectedServer == null) {
      return;
    }

    setState(() => _checking = true);
    final refreshed = await _loadTables(hall);
    if (!mounted) return;
    setState(() => _checking = false);
    final table = _table;
    final server = _server;
    if (!refreshed || _hall?.id != hall.id ||
        table?.id != selectedTable.id || server?.id != selectedServer.id) {
      return;
    }

    context.read<OrderProvider>().setTableDetails(
      hall: hall,
      table: table!,
      server: server!,
    );
    _goOn();
  }

  void _goOn() {
    if (widget.changeOnly) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const MenuScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hallIndex = _halls.indexWhere((hall) => hall.id == _hall?.id);
    final canContinue = !_loading && !_checking && !_loadFailed &&
        (_table != null || _waiting) && _server != null;
    final allTaken = _tables.isNotEmpty && _tables.every((t) => t.status != TableStatus.free);
    final waitingRow = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _WaitingRow(
        selected: _waiting,
        highlighted: allTaken,
        onTap: _checking
            ? null
            : () => setState(() {
                _waiting = true;
                _table = null;
                _selectionExpired = false;
              }),
      ),
    );

    return Scaffold(
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(AppDimensions.screenPadding),
        child: PrimaryButton(
          label: widget.changeOnly ? 'Save table' : 'Continue to menu',
          loading: _checking,
          onPressed: canContinue ? _continue : null,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: 'Select an available table',
              subtitle: _hall == null
                  ? 'Dine-in'
                  : '${_hall!.name} · ${_tables.length} tables',
            ),
            if (_halls.length > 1)
              PillScroller(
                options: [for (final hall in _halls) hall.name],
                selectedIndex: hallIndex,
                onChanged: (index) {
                  if (!_checking && _hall?.id != _halls[index].id) {
                    _loadTables(_halls[index]);
                  }
                },
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadInitial,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppDimensions.screenPadding),
                  children: [
                    if (_loadFailed) ...[
                      const NoteBanner(
                        text: 'Could not refresh tables. Try again.',
                        type: NoteType.error,
                      ),
                      TextButton(
                        onPressed: _loadInitial,
                        child: const Text('Try again'),
                      ),
                    ] else if (_loading && !_checking)
                      const SkeletonList(count: 3, itemHeight: 68)
                    else ...[
                      if (_selectionExpired) ...[
                        const NoteBanner(
                          text: 'That table is no longer available. Choose another table.',
                          type: NoteType.warning,
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (allTaken) ...[
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: NoteBanner(
                            text: 'All tables are taken. Send the order now and assign a table later.',
                            type: NoteType.info,
                          ),
                        ),
                        waitingRow,
                      ],
                      if (_tables.isEmpty)
                        Text(
                          _hall == null
                              ? 'No dining areas configured.'
                              : 'No tables in this dining area.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      for (final table in _tables)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _TableRow(
                            table: table,
                            selected: table.id == _table?.id,
                            onTap: !_checking && table.status == TableStatus.free
                                ? () => setState(() {
                                    _table = table;
                                    _waiting = false;
                                    _selectionExpired = false;
                                  })
                                : null,
                          ),
                        ),
                      if (!allTaken && _hall != null) waitingRow,
                      if (_tables.isNotEmpty || _waiting) ...[
                        const SizedBox(height: 8),
                        Text('Server', style: theme.textTheme.titleMedium),
                        const SizedBox(height: 8),
                        if (_servers.isEmpty)
                          const NoteBanner(
                            text: 'No servers available for assignment.',
                            type: NoteType.warning,
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final server in _servers)
                                Pill(
                                  label: '${server.name} (${server.employeeCode})',
                                  selected: server.id == _server?.id,
                                  onTap: _checking
                                      ? null
                                      : () => setState(() => _server = server),
                                ),
                            ],
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaitingRow extends StatelessWidget {
  const _WaitingRow({
    required this.selected,
    required this.highlighted,
    required this.onTap,
  });

  final bool selected;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    return Semantics(
      selected: selected,
      button: true,
      enabled: onTap != null,
      child: InfoCard(
        onTap: onTap,
        color: selected
            ? scheme.primaryContainer
            : highlighted
                ? scheme.secondaryContainer
                : scheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(Icons.hourglass_top_outlined, color: fg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Assign table later (waiting)',
                    style: theme.textTheme.titleMedium?.copyWith(color: fg, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The order goes to the kitchen now; assign a table when one is free',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle_outline, color: scheme.onPrimaryContainer),
            ],
          ],
        ),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.table,
    required this.selected,
    required this.onTap,
  });

  final DiningTable table;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final (label, statusColor) = switch (table.status) {
      TableStatus.free => (
        'Available',
        isDark ? AppColors.darkSuccess.foreground : AppColors.lightSuccess.foreground,
      ),
      TableStatus.occupied => (
        'Occupied',
        isDark ? AppColors.darkError.foreground : AppColors.lightError.foreground,
      ),
      TableStatus.billed => (
        'Billed',
        isDark ? AppColors.darkWarning.foreground : AppColors.lightWarning.foreground,
      ),
    };
    final number = table.tableNumber.toString().padLeft(2, '0');
    return Semantics(
      selected: selected,
      button: true,
      enabled: onTap != null,
      child: InfoCard(
        onTap: onTap,
        color: selected ? scheme.primaryContainer : scheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'T$number · $label',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: selected ? scheme.onPrimaryContainer : statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${table.capacity} seats',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle_outline, color: scheme.onPrimaryContainer),
            ],
          ],
        ),
      ),
    );
  }
}
