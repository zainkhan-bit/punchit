import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/layout.dart';
import '../data/pos_repository.dart';
import '../models/models.dart';
import '../providers/order_provider.dart';
import '../widgets/branding.dart';
import '../widgets/ui_kit.dart';
import 'admin/admin_home_screen.dart';
import 'kitchen/kitchen_queue_screen.dart';
import 'order_type_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _codeCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _codeFocus = FocusNode();
  final _pinFocus = FocusNode();
  bool _loading = false;
  bool _showPin = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _pinCtrl.dispose();
    _codeFocus.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_loading) return;

    final code = _codeCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (code.isEmpty) {
      setState(() => _error = 'Enter your employee ID.');
      _codeFocus.requestFocus();
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Enter a four-digit PIN.');
      _pinFocus.requestFocus();
      return;
    }

    final repository = context.read<PosRepository>();
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _showPin = false;
      _error = null;
    });

    final Staff? staff;
    try {
      staff = await repository.login(code, pin);
    } on PosRuleException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Unable to sign in right now. Try again.';
      });
      return;
    }
    if (!mounted) return;

    if (staff == null) {
      _pinCtrl.clear();
      setState(() {
        _loading = false;
        _error = 'Employee ID or PIN is incorrect.';
      });
      _pinFocus.requestFocus();
      return;
    }

    _pinCtrl.clear();
    context.read<OrderProvider>().login(staff);
    final Route<void> next = staff.isAdmin
        ? MaterialPageRoute(builder: (_) => const AdminHomeScreen())
        : staff.role == StaffRoles.kitchen
        ? MaterialPageRoute(builder: (_) => const KitchenQueueScreen())
        : OrderTypeScreen.route();
    Navigator.of(context).pushReplacement(next);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final offline = !context.watch<PosRepository>().syncsAcrossDevices;
    final secondaryText = TextStyle(color: scheme.onSurface, fontSize: 14);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            const logo = [AppLogo(), SizedBox(height: 12)];
            final branding = <Widget>[
                    Text(
                      'punchit.',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('Your restaurant. In sync.', style: secondaryText),
            ];
            final form = <Widget>[
                    Semantics(
                      header: true,
                      child: const Text(
                        'Welcome back',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('Sign in to your employee workspace.', style: secondaryText),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _codeCtrl,
                      focusNode: _codeFocus,
                      readOnly: _loading,
                      textCapitalization: TextCapitalization.characters,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Employee ID',
                        hintText: 'Enter employee ID',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _pinCtrl,
                      focusNode: _pinFocus,
                      readOnly: _loading,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      obscureText: !_showPin,
                      autocorrect: false,
                      enableSuggestions: false,
                      maxLength: 4,
                      onFieldSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Security PIN',
                        hintText: 'Enter four-digit PIN',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        counterText: '',
                        suffixIcon: IconButton(
                          tooltip: _showPin ? 'PIN chhupao' : 'PIN dikhao',
                          constraints: const BoxConstraints(
                            minWidth: AppDimensions.minTouchTarget,
                            minHeight: AppDimensions.minTouchTarget,
                          ),
                          icon: Icon(
                            _showPin
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: _loading
                              ? null
                              : () => setState(() => _showPin = !_showPin),
                        ),
                      ),
                    ),
                    if (_error case final message?) ...[
                      const SizedBox(height: 12),
                      NoteBanner(text: message, type: NoteType.error),
                    ],
                    const SizedBox(height: 20),
                    PrimaryButton(
                      label: 'Sign in',
                      loading: _loading,
                      onPressed: _login,
                    ),
                    const SizedBox(height: 16),
                    Text('Need help? Contact your manager.', style: secondaryText),
                    if (offline) ...[
                      const SizedBox(height: 12),
                      const NoteBanner(text: 'Demo mode · Offline', type: NoteType.warning),
                    ],
                    const SizedBox(height: 24),
                    const CreditsLine(),
            ];
            if (isLandscape(constraints)) {
              // Phone on its side: branding left, form right so the fields stay on screen.
              return Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(AppDimensions.screenPadding),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [...logo, ...branding],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(AppDimensions.screenPadding),
                      children: form,
                    ),
                  ),
                ],
              );
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    AppDimensions.screenPadding,
                    24,
                    AppDimensions.screenPadding,
                    24,
                  ),
                  children: [
                    // The logo sits where the old top padding was, so the form does not move down.
                    ...logo,
                    ...branding,
                    const SizedBox(height: 24),
                    ...form,
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
