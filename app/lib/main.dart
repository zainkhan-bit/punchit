import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_theme.dart';
import 'data/firestore_pos_repository.dart';
import 'data/local_store.dart';
import 'data/mock_pos_repository.dart';
import 'data/pos_repository.dart';
import 'firebase_options.dart';
import 'providers/order_provider.dart';
import 'screens/login_screen.dart';
import 'widgets/branding.dart';
import 'widgets/connection_banner.dart';
import 'widgets/presence_reporter.dart';
import 'widgets/ui_kit.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const WorkspaceStartup());
}

Future<PosRepository> openRepository({
  bool? demoMode,
}) async {
  final useDemo = demoMode ??
      (const bool.hasEnvironment('PUNCHIT_DEMO_MODE')
          ? const bool.fromEnvironment('PUNCHIT_DEMO_MODE')
          : !kIsWeb && defaultTargetPlatform == TargetPlatform.linux);
  if (kDebugMode && useDemo) {
    final prefs = await SharedPreferences.getInstance();
    return MockPosRepository(store: SharedPrefsStore(prefs), sampleOrders: false);
  }

  if (Firebase.apps.every((app) => app.name != '[DEFAULT]')) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  // Keep the workspace on the device so the next launch can show it before the network answers.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  // firestore.rules allow only signed-in users; staff login stays on PIN.
  final auth = FirebaseAuth.instance;
  // currentUser is null until the saved session is restored; wait for it, or every launch makes a new user.
  final saved = auth.currentUser ??
      await auth.authStateChanges().first.timeout(const Duration(seconds: 5), onTimeout: () => null);
  if (saved == null) {
    await auth.signInAnonymously().timeout(const Duration(seconds: 10));
  }
  // Seeds the menu, tables and staff only when punchit/state is missing; existing data is kept.
  final repo = FirestorePosRepository(FirebaseFirestore.instance, allowDemoData: true, sampleOrders: false);
  try {
    await repo.start().timeout(const Duration(seconds: 10));
    return repo;
  } catch (_) {
    await repo.dispose();
    rethrow;
  }
}

class WorkspaceStartup extends StatefulWidget {
  const WorkspaceStartup({super.key, this.open = openRepository});

  final Future<PosRepository> Function() open;

  @override
  State<WorkspaceStartup> createState() => _WorkspaceStartupState();
}

class _WorkspaceStartupState extends State<WorkspaceStartup> {
  late Future<PosRepository> _repository;

  @override
  void initState() {
    super.initState();
    _repository = _start();
  }

  Future<PosRepository> _start() async {
    try {
      return await widget.open();
    } catch (error, stackTrace) {
      if (kDebugMode) debugPrint('Workspace startup failed: $error\n$stackTrace');
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final attempt = _repository;
    return FutureBuilder<PosRepository>(
      future: attempt,
      builder: (context, snapshot) {
        if (snapshot.data case final repository?) {
          return MultiProvider(
            providers: [
              Provider<PosRepository>.value(value: repository),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
            ],
            child: const PresenceReporter(child: PunchItApp()),
          );
        }
        return PunchItApp(
          home: Scaffold(
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppDimensions.screenPadding),
                      child: snapshot.connectionState != ConnectionState.done
                          ? const Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppLogo(size: 96),
                                  SizedBox(height: 24),
                                  CircularProgressIndicator(
                                    semanticsLabel: 'Connecting to your workspace',
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Workspace unavailable',
                                    style: Theme.of(context).textTheme.headlineSmall,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Check your connection and try again. '
                                  'If this continues, contact your manager.',
                                ),
                                if (kDebugMode && snapshot.hasError) ...[
                                  const SizedBox(height: 12),
                                  SelectableText(
                                    '${snapshot.error}',
                                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                PrimaryButton(
                                  label: 'Try again',
                                  onPressed: () {
                                    if (!identical(attempt, _repository)) return;
                                    setState(() {
                                      _repository = _start();
                                    });
                                  },
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The centered phone/desktop frame is only for web and desktop windows.
bool get usesDeviceFrame =>
    kIsWeb ||
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.linux;

/// Root application widget configuring Theme, Navigation & Responsive Multi-Device Frame.
class PunchItApp extends StatelessWidget {
  const PunchItApp({
    super.key,
    this.home = const LoginScreen(),
    this.themeMode = ThemeMode.light,
  });

  final Widget home;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PunchIt',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      builder: (context, child) {
        final content = _withConnectionBanner(context, child!);
        final media = MediaQuery.of(context);
        // Phones and tablets always use the whole screen, in both orientations.
        if (!usesDeviceFrame) return content;
        final desktop = media.size.width > 900;
        if (!desktop && media.size.width <= 500) return content;
        return Container(
          color: const Color(0xFF0D1411),
          child: Center(
            child: ConstrainedBox(
              constraints: desktop
                  ? const BoxConstraints(maxWidth: 1400, maxHeight: 1000)
                  : const BoxConstraints(maxWidth: 480, maxHeight: 920),
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(desktop ? 16 : 24),
                  boxShadow: [
                    desktop
                        ? const BoxShadow(color: Colors.black38, blurRadius: 32, spreadRadius: 8)
                        : const BoxShadow(color: Colors.black54, blurRadius: 24, spreadRadius: 4),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                // Screens inside the frame must see the frame's size, not the window's.
                child: LayoutBuilder(
                  builder: (context, box) => MediaQuery(
                    data: media.copyWith(size: box.biggest),
                    child: content,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      home: home,
    );
  }
}

/// The network banner sits above every screen once the workspace is open.
Widget _withConnectionBanner(BuildContext context, Widget child) {
  final PosRepository repository;
  try {
    repository = Provider.of<PosRepository>(context, listen: false);
  } on ProviderNotFoundException {
    return child; // Still starting up: no workspace yet.
  }
  return ConnectionBanner(issue: repository.syncIssue, child: child);
}
