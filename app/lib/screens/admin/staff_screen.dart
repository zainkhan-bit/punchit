import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../data/pos_repository.dart';
import '../../models/models.dart';
import '../../providers/order_provider.dart';
import '../../widgets/admin_widgets.dart';
import '../../widgets/ui_kit.dart';
import '../../widgets/admin_guard.dart';

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  List<Staff> _staff = [];
  int _tab = 0;
  String? _banner;
  bool _loading = true;
  bool _loadFailed = false;

  static const _permissions = {
    StaffRoles.superAdmin: 'Full SaaS platform & tenant management',
    StaffRoles.owner: 'Full restaurant ownership & settings',
    StaffRoles.manager: 'Menu, staff, settings and reports',
    StaffRoles.waiter: 'Orders, tables and payments',
    StaffRoles.server: 'Orders, tables and payments',
    StaffRoles.kitchen: 'Kitchen queue and order readiness',
    StaffRoles.cashier: 'Cash, card, discount & bill receipts',
    StaffRoles.inventoryManager: 'Dedicated inventory workflow unavailable',
    StaffRoles.accountant: 'Dedicated accounting workflow unavailable',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = [...await context.read<PosRepository>().getAllStaff()];
      if (!mounted) return;
      list.sort((a, b) {
        if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
        final role = StaffRoles.all.indexOf(a.role).compareTo(StaffRoles.all.indexOf(b.role));
        return role != 0 ? role : a.name.compareTo(b.name);
      });
      setState(() {
        _staff = list;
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

  Future<void> _openForm([Staff? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _StaffDialog(existing: existing),
    );
    if (mounted && saved == true) {
      setState(() => _banner = existing == null
          ? 'Staff account created.'
          : '${existing.name} updated.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!canUseAdmin(context)) return const NoAccessScreen();
    final active = _staff.where((s) => s.isActive).length;
    final roles = _staff.map((s) => s.role).toSet().length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: 'Staff & access',
              subtitle: _loading || _loadFailed ? null : '$active active accounts · $roles roles',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (_banner != null) ...[
                    NoteBanner(text: _banner!, type: NoteType.success),
                    const SizedBox(height: 10),
                  ],
                  PillTabs(
                    options: const ['Team members', 'Permissions'],
                    selectedIndex: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loadFailed
                  ? Center(
                      child: FilledButton(
                        onPressed: _load,
                        child: const Text('Retry loading staff'),
                      ),
                    )
                  : _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.all(AppDimensions.screenPadding),
                      children: _tab == 0 ? _membersList() : _permissionsList(),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppDimensions.screenPadding),
              child: PrimaryButton(label: 'Add staff member', onPressed: _loading || _loadFailed ? null : () => _openForm()),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _membersList() => [
        if (_staff.isEmpty)
          const EmptyHint(icon: Icons.people_outline, text: 'No staff accounts yet'),
        for (final s in _staff)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ListRowCard(
              title: s.name,
              subtitle: 'ID ${s.employeeCode} · ${StaffRoles.label(s.role)} · '
                  '${s.isActive ? 'Active' : 'Inactive'}',
              onTap: () => _openForm(s),
            ),
          ),
      ];

  List<Widget> _permissionsList() => [
        for (final role in StaffRoles.all)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ListRowCard(
              title: '${StaffRoles.label(role)} · '
                  '${_staff.where((s) => s.role == role && s.isActive).length} active',
              subtitle: _permissions[role],
              trailing: const SizedBox.shrink(),
            ),
          ),
      ];
}

class _StaffDialog extends StatefulWidget {
  final Staff? existing;

  const _StaffDialog({this.existing});

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  final _pin = TextEditingController();
  late String _role;
  late bool _active;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _name = TextEditingController(text: s?.name ?? '');
    _code = TextEditingController(text: s?.employeeCode ?? '');
    _role = s?.role ?? StaffRoles.server;
    _active = s?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    final pin = _pin.text.trim();
    try {
      final saved = await context.read<PosRepository>().saveStaff(
            Staff(
              id: widget.existing?.id ?? 0,
              employeeCode: _code.text,
              name: _name.text,
              role: _role,
              isActive: _active,
            ),
            newPin: pin.isEmpty ? null : pin,
          );
      if (!mounted) return;
      final order = context.read<OrderProvider>();
      if (order.loggedInStaff?.id == saved.id) order.login(saved);
      Navigator.pop(context, true);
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
    final me = context.read<OrderProvider>().loggedInStaff;
    final isMe = me != null && me.id == widget.existing?.id;

    return AlertDialog(
      title: Text(_isNew ? 'Add staff member' : 'Edit staff member'),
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
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: V.req,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Employee code (Server ID)',
                    hintText: 'e.g. S104',
                  ),
                  validator: V.req,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Role'),
                  // An older role stays visible but cannot be picked again.
                  items: [
                    for (final r in {...StaffRoles.assignable, _role})
                      DropdownMenuItem(
                        value: r,
                        enabled: StaffRoles.assignable.contains(r),
                        child: Text(StaffRoles.label(r)),
                      ),
                  ],
                  onChanged:
                      isMe ? null : (v) => setState(() => _role = v ?? _role),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pin,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  maxLength: 4,
                  decoration: InputDecoration(
                    labelText: _isNew ? 'PIN (4 digits)' : 'New PIN',
                    helperText:
                        _isNew ? null : 'Leave blank to keep the current PIN',
                  ),
                  validator: (v) =>
                      (!_isNew && (v ?? '').trim().isEmpty) ? null : V.pin(v),
                ),
                if (!isMe)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    subtitle: const Text('Inactive accounts cannot sign in.'),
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
