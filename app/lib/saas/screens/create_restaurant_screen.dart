import 'package:flutter/material.dart';

import '../../widgets/ui_kit.dart';
import '../saas_models.dart';
import '../saas_service.dart';
import '../saas_session.dart';
import '../saas_ui.dart';
import 'delete_account.dart';

/// Step 2 of sign-up: the restaurant's details and the owner's PIN for the staff screens.
class CreateRestaurantScreen extends StatefulWidget {
  const CreateRestaurantScreen({super.key, required this.service, required this.email, required this.onCreated});

  final SaasService service;
  final String email;
  final VoidCallback onCreated;

  @override
  State<CreateRestaurantScreen> createState() => _CreateRestaurantScreenState();
}

class _CreateRestaurantScreenState extends State<CreateRestaurantScreen> {
  final _restaurant = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  final _city = TextEditingController();
  final _pin = TextEditingController();
  bool _agreed = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_restaurant, _owner, _phone, _city, _pin]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (!_agreed) {
      setState(() => _error = 'Accept the terms of service to continue.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.createRestaurant(
        restaurantName: _restaurant.text,
        ownerName: _owner.text,
        phone: _phone.text,
        city: _city.text,
        ownerPin: _pin.text,
      );
      widget.onCreated();
    } on SaasException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).colorScheme.onSurfaceVariant;
    return SaasPage(
      title: 'Register your restaurant',
      subtitle: 'Step 2 of 2 · signed in as ${widget.email}',
      actions: TextButton(onPressed: _busy ? null : widget.service.signOut, child: const Text('Sign out')),
      children: [
        TextField(
          key: const ValueKey('r-name'),
          controller: _restaurant,
          readOnly: _busy,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Restaurant name'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('r-owner'),
          controller: _owner,
          readOnly: _busy,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('r-phone'),
          controller: _phone,
          readOnly: _busy,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(labelText: 'Phone', hintText: '03xx xxxxxxx'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('r-city'),
          controller: _city,
          readOnly: _busy,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'City'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('r-pin'),
          controller: _pin,
          readOnly: _busy,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 4,
          decoration: const InputDecoration(
            labelText: 'Your 4-digit PIN',
            helperText: 'Your employee ID will be O001. Use the PIN on staff devices.',
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          key: const ValueKey('r-terms'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _agreed,
          onChanged: _busy ? null : (v) => setState(() => _agreed = v ?? false),
          title: const Text('I accept the PunchIt terms of service and privacy policy'),
        ),
        Text(
          'Your restaurant starts with a sample menu and tables you can edit. '
          '${PlatformContact.name} reviews new restaurants; you get a ${Plan.trialLength.inDays}-day free trial once approved.',
          style: TextStyle(fontSize: 12, color: secondary),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          NoteBanner(text: _error!, type: NoteType.error),
        ],
        const SizedBox(height: 20),
        PrimaryButton(label: 'Submit for approval', loading: _busy, onPressed: _create),
        const SizedBox(height: 16),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: _busy ? null : () => deleteRestaurantAndAccount(context, widget.service),
          child: const Text('Delete this account'),
        ),
      ],
    );
  }
}
