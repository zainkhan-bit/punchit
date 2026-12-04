import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/ui_kit.dart';
import '../../widgets/admin_guard.dart';

class StationsScreen extends StatefulWidget {
  const StationsScreen({super.key});

  @override
  State<StationsScreen> createState() => _StationsScreenState();
}

class _StationsScreenState extends State<StationsScreen> {
  List<Station> _stations = [];
  List<MenuCategory> _categories = [];
  bool _loading = true;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final repo = context.read<PosRepository>();
      final stations = await repo.getStations();
      final cats = await repo.getCategories();
      if (!mounted) return;
      setState(() {
        _stations = stations;
        _categories = cats;
        _loading = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  String _routesText(Station s) {
    if (s.type == StationType.expo) return 'Full order';
    final names = _categories
        .where((c) => c.stationId == s.id)
        .map((c) => c.name)
        .join(', ');
    return names.isEmpty ? 'No linked categories' : names;
  }

  Future<void> _openForm([Station? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _StationDialog(existing: existing),
    );
    if (mounted && saved == true) _load();
  }

  Future<void> _delete(Station s) async {
    if (!await confirmDelete(context, '"${s.name}"')) return;
    if (!mounted) return;
    try {
      await context.read<PosRepository>().deleteStation(s.id);
      if (!mounted) return;
      showMessage(context,
          '${s.name} delete ho gaya. Is ki categories ab sirf Cut Table pe jayengi.');
      _load();
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kitchen Stations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _loading || _loadFailed ? null : () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Station'),
      ),
      body: _loadFailed
          ? Center(
              child: FilledButton(
                onPressed: _load,
                child: const Text('Retry loading stations'),
              ),
            )
          : _loading
          ? const Center(child: CircularProgressIndicator())
          : _stations.isEmpty
              ? const EmptyHint(icon: Icons.print, text: 'No kitchen stations yet')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenPadding, 8, AppDimensions.screenPadding, 88,
                  ),
                  itemCount: _stations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final s = _stations[i];
                    final printer = s.printerIp == null
                        ? 'No printer configured'
                        : 'Printer ${s.printerIp}:${s.printerPort}';
                    return InfoCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                      onTap: () => _openForm(s),
                      leading: Icon(
                        s.type == StationType.expo
                            ? Icons.receipt_long
                            : Icons.soup_kitchen,
                        color: s.isActive ? cs.primary : cs.outline,
                      ),
                      title: Text(
                          '${s.name}${s.isActive ? '' : '  (inactive)'}'),
                      subtitle: Text('${_routesText(s)}\n$printer'),
                      isThreeLine: true,
                      trailing: EditDeleteMenu(
                        onEdit: () => _openForm(s),
                        onDelete: () => _delete(s),
                      ),
                      ),
                    );
                  },
                ),
    );
  }
}

class _StationDialog extends StatefulWidget {
  final Station? existing;

  const _StationDialog({this.existing});

  @override
  State<_StationDialog> createState() => _StationDialogState();
}

class _StationDialogState extends State<_StationDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _ip;
  late final TextEditingController _port;
  late StationType _type;
  late bool _active;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _name = TextEditingController(text: s?.name ?? '');
    _ip = TextEditingController(text: s?.printerIp ?? '');
    _port = TextEditingController(text: '${s?.printerPort ?? 9100}');
    _type = s?.type ?? StationType.item;
    _active = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _ip.dispose();
    _port.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<PosRepository>().saveStation(Station(
            id: widget.existing?.id ?? 0,
            name: _name.text,
            type: _type,
            printerIp: _ip.text.trim().isEmpty ? null : _ip.text.trim(),
            printerPort: int.parse(_port.text.trim()),
            isActive: _active,
          ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'New Station' : 'Edit Station'),
      content: SizedBox(
        width: 400,
        child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                    labelText: 'Station name', hintText: 'e.g. Pizza Make Table'),
                validator: V.req,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<StationType>(
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Station type'),
                items: const [
                  DropdownMenuItem(value: StationType.item, child: Text('Item station')),
                  DropdownMenuItem(value: StationType.expo, child: Text('Cut Table')),
                ],
                onChanged: (type) => setState(() => _type = type ?? _type),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _type == StationType.item
                      ? 'Receives tickets for routed items.'
                      : 'Receives a ticket for every item in the order.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _ip,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Printer IP (optional)',
                  hintText: '192.168.1.50',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _port,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Printer port'),
                validator: V.intMin(1),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              FormError(_error),
            ],
          ),
        ),
      ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        SaveButton(saving: _saving, onPressed: _save),
      ],
    );
  }
}
