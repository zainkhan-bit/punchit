import 'package:flutter/material.dart';

import '../../widgets/branding.dart';
import '../../widgets/ui_kit.dart';
import '../saas_models.dart';
import '../saas_service.dart';
import '../saas_ui.dart';

/// First screen on a phone that is not signed in: owner account or staff device.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.service, required this.onChanged, this.deviceWasRemoved = false});

  final SaasService service;
  final VoidCallback onChanged;
  final bool deviceWasRemoved;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SaasPage(
      title: 'Welcome to PunchIt',
      subtitle: 'Restaurant orders, kitchen and reports in one app',
      showBack: false,
      children: [
        const SizedBox(height: 8),
        const Center(child: AppLogo(size: 96)),
        const SizedBox(height: 24),
        if (deviceWasRemoved) ...[
          const NoteBanner(
            text: 'The owner removed this device from the restaurant. Ask for a new link code to use it again.',
            type: NoteType.warning,
          ),
          const SizedBox(height: 16),
        ],
        Text('Restaurant owner', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Sign in with your e-mail, or register your restaurant.',
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        PrimaryButton(
          label: 'Owner sign in',
          onPressed: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => OwnerAuthScreen(service: service, startWithSignUp: false))),
        ),
        const SizedBox(height: 8),
        SecondaryButton(
          label: 'Register a new restaurant',
          onPressed: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => OwnerAuthScreen(service: service, startWithSignUp: true))),
        ),
        const SizedBox(height: 28),
        Text('Staff phone or tablet', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Link this device to your restaurant with a code from the owner. Staff then sign in with their PIN.',
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        SecondaryButton(
          label: 'Link this device',
          onPressed: () => Navigator.push(context,
              MaterialPageRoute<void>(builder: (_) => LinkDeviceScreen(service: service, onLinked: onChanged))),
        ),
        const SizedBox(height: 28),
        const CreditsLine(),
      ],
    );
  }
}

/// Owner sign in, sign up and password reset.
class OwnerAuthScreen extends StatefulWidget {
  const OwnerAuthScreen({super.key, required this.service, required this.startWithSignUp});

  final SaasService service;
  final bool startWithSignUp;

  @override
  State<OwnerAuthScreen> createState() => _OwnerAuthScreenState();
}

class _OwnerAuthScreenState extends State<OwnerAuthScreen> {
  late bool _signUp = widget.startWithSignUp;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    String? problem;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      problem = 'Enter a valid e-mail address.';
    } else if (password.length < 6) {
      problem = 'Use a password of at least 6 characters.';
    } else if (_signUp && password != _confirm.text) {
      problem = 'The two passwords do not match.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      if (_signUp) {
        await widget.service.signUpOwner(email, password);
      } else {
        await widget.service.signIn(email, password);
      }
      // The account screens take over once the sign-in lands.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } on SaasException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Type your e-mail above first, then tap Forgot password.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.service.sendPasswordReset(email);
      if (mounted) setState(() => _info = 'A password reset link was sent to $email.');
    } on SaasException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SaasPage(
      title: _signUp ? 'Create owner account' : 'Owner sign in',
      subtitle: _signUp ? 'Step 1 of 2 · your login' : 'Use the e-mail you registered with',
      children: [
        TextField(
          key: const ValueKey('owner-email'),
          controller: _email,
          readOnly: _busy,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'E-mail'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('owner-password'),
          controller: _password,
          readOnly: _busy,
          obscureText: !_showPassword,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Password',
            helperText: _signUp ? 'At least 6 characters' : null,
            suffixIcon: IconButton(
              tooltip: _showPassword ? 'Hide password' : 'Show password',
              icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ),
        ),
        if (_signUp) ...[
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('owner-confirm'),
            controller: _confirm,
            readOnly: _busy,
            obscureText: !_showPassword,
            decoration: const InputDecoration(labelText: 'Confirm password'),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          NoteBanner(text: _error!, type: NoteType.error),
        ],
        if (_info != null) ...[
          const SizedBox(height: 12),
          NoteBanner(text: _info!, type: NoteType.success),
        ],
        const SizedBox(height: 20),
        PrimaryButton(label: _signUp ? 'Create account' : 'Sign in', loading: _busy, onPressed: _submit),
        const SizedBox(height: 8),
        if (!_signUp) TextButton(onPressed: _busy ? null : _reset, child: const Text('Forgot password')),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() {
                    _signUp = !_signUp;
                    _error = null;
                    _info = null;
                  }),
          child: Text(_signUp ? 'Already have an account? Sign in' : 'New restaurant? Create an account'),
        ),
      ],
    );
  }
}

/// Links a staff phone or tablet to a restaurant.
class LinkDeviceScreen extends StatefulWidget {
  const LinkDeviceScreen({super.key, required this.service, required this.onLinked});

  final SaasService service;
  final VoidCallback onLinked;

  @override
  State<LinkDeviceScreen> createState() => _LinkDeviceScreenState();
}

class _LinkDeviceScreenState extends State<LinkDeviceScreen> {
  final _restaurant = TextEditingController();
  final _code = TextEditingController();
  final _name = TextEditingController(text: 'Counter tablet');
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _restaurant.dispose();
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.linkThisDevice(
        restaurantCode: _restaurant.text,
        linkCode: _code.text,
        deviceName: _name.text,
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      widget.onLinked();
    } on SaasException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SaasPage(
      title: 'Link this device',
      subtitle: 'Owner: Settings → Subscription & devices → Link a device',
      children: [
        TextField(
          key: const ValueKey('link-restaurant'),
          controller: _restaurant,
          readOnly: _busy,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'Restaurant code', hintText: 'e.g. K7M2QP', counterText: ''),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('link-code'),
          controller: _code,
          readOnly: _busy,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'Link code', hintText: '6 digits, valid 10 minutes', counterText: ''),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const ValueKey('link-name'),
          controller: _name,
          readOnly: _busy,
          decoration: const InputDecoration(labelText: 'Device name'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          NoteBanner(text: _error!, type: NoteType.error),
        ],
        const SizedBox(height: 20),
        PrimaryButton(label: 'Link device', loading: _busy, onPressed: _link),
      ],
    );
  }
}
