import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';

/// Runs the approved action; a [PosRuleException] keeps the dialog open with its message.
typedef ApprovedAction = Future<void> Function(int approverId, String reason, int quantity);

/// Asks a manager or owner to approve a void or cancel. A logged-in manager or owner
/// only gives a reason; anyone else needs a manager's or owner's ID and PIN. The PIN
/// check never changes who is logged in on this phone. Returns true once [onApprove] succeeds.
Future<bool> showApprovalDialog(
  BuildContext context, {
  required String title,
  required String actionLabel,
  required ApprovedAction onApprove,
  int maxQuantity = 1,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _ApprovalDialog(
      title: title,
      actionLabel: actionLabel,
      onApprove: onApprove,
      maxQuantity: maxQuantity,
    ),
  );
  return ok == true;
}

class _ApprovalDialog extends StatefulWidget {
  final String title;
  final String actionLabel;
  final ApprovedAction onApprove;
  final int maxQuantity;

  const _ApprovalDialog({
    required this.title,
    required this.actionLabel,
    required this.onApprove,
    required this.maxQuantity,
  });

  @override
  State<_ApprovalDialog> createState() => _ApprovalDialogState();
}

class _ApprovalDialogState extends State<_ApprovalDialog> {
  final _code = TextEditingController();
  final _pin = TextEditingController();
  final _reason = TextEditingController();
  late int _quantity = widget.maxQuantity;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _pin.dispose();
    _reason.dispose();
    super.dispose();
  }

  Staff? get _selfApprover {
    final staff = context.read<OrderProvider>().loggedInStaff;
    final canApprove = staff != null &&
        (staff.role == StaffRoles.manager || staff.role == StaffRoles.owner);
    return canApprove ? staff : null;
  }

  Future<void> _approve() async {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Enter a reason.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = context.read<PosRepository>();
    try {
      var approver = _selfApprover;
      if (approver == null) {
        // Only checks the PIN; the logged-in staff on this phone stays the same.
        approver = await repo.login(_code.text, _pin.text);
        if (approver == null) {
          if (mounted) {
            setState(() {
              _busy = false;
              _error = 'Employee ID or PIN is incorrect.';
            });
          }
          return;
        }
      }
      await widget.onApprove(approver.id, reason, _quantity);
      if (mounted) Navigator.pop(context, true);
    } on PosRuleException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not save. Check the order and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final needsPin = _selfApprover == null;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (needsPin) ...[
            const Text('A manager or owner must approve this.'),
            const SizedBox(height: 8),
            TextField(
              controller: _code,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Manager/Owner ID'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(labelText: 'PIN', counterText: ''),
            ),
            const SizedBox(height: 8),
          ],
          if (widget.maxQuantity > 1)
            Row(
              children: [
                const Expanded(child: Text('Quantity')),
                IconButton(
                  tooltip: 'Less',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: _busy || _quantity <= 1 ? null : () => setState(() => _quantity--),
                ),
                Text('$_quantity of ${widget.maxQuantity}'),
                IconButton(
                  tooltip: 'More',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: _busy || _quantity >= widget.maxQuantity
                      ? null
                      : () => setState(() => _quantity++),
                ),
              ],
            ),
          TextField(
            controller: _reason,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Reason (required)'),
          ),
          if (_error case final error?)
            Text(error, style: TextStyle(color: scheme.error)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _approve,
          child: Text(widget.actionLabel),
        ),
      ],
    );
  }
}
