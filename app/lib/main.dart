import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_theme.dart';
import 'core/layout.dart';
import 'data/local_store.dart';
import 'data/mock_pos_repository.dart';
import 'data/pos_repository.dart';
import 'firebase_options.dart';
import 'providers/order_provider.dart';
import 'saas/auth_gateway.dart';
import 'saas/saas_root.dart';
import 'saas/saas_service.dart';
import 'screens/login_screen.dart';
import 'widgets/branding.dart';
import 'widgets/connection_banner.dart';
import 'widgets/presence_reporter.dart';
import 'widgets/ui_kit.dart';

/// Offline demo on this device (debug only): `--dart-define=PUNCHIT_DEMO_MODE=true`,
/// and the default for Linux desktop debug runs.
bool get useDemoMode =>
    kDebugMode &&
    (const bool.hasEnvironment('PUNCHIT_DEMO_MODE')
        ? const bool.fromEnvironment('PUNCHIT_DEMO_MODE')
        : !kIsWeb && defaultTargetPlatform == TargetPlatform.linux);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(useDemoMode ? const WorkspaceStartup() : const SaasStartup());
}

/// The offline demo workspace, saved on this device.
Future<PosRepository> openRepository() async {
  final prefs = await SharedPreferences.getInstance();
  return MockPosRepository(store: SharedPrefsStore(prefs), sampleOrders: false);
}

Future<SaasService> _openSaas() async {
  if (Firebase.apps.every((app) => app.name != '[DEFAULT]')) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  // Keep each restaurant's workspace on the device so the next launch opens before the network answers.
  FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);
  return SaasService(FirebaseFirestore.instance, FirebaseAuthGateway(FirebaseAuth.instance));
}

/// PunchIt as a multi-restaurant service on Firebase.
class SaasStartup extends StatefulWidget {
  const SaasStartup({super.key});

  @override
  State<SaasStartup> createState() => _SaasStartupState();
}

class _SaasStartupState extends State<SaasStartup> {
  late Future<SaasService> _service = _openSaas();

  @override
  Widget build(BuildContext context) => FutureBuilder<SaasService>(
        future: _service,
        builder: (context, snap) {
          if (snap.data case final service?) return SaasRoot(service: service);
          if (snap.hasError) {
            return PunchItApp(
              home: Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('PunchIt could not start. Check the connection.'),
                        const SizedBox(height: 16),
                        PrimaryButton(label: 'Try again', onPressed: () => setState(() => _service = _openSaas())),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return const PunchItApp(home: Scaffold(body: Center(child: AppLogo(size: 96))));
        },
      );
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
        final content = AdaptiveDensity(child: _withConnectionBanner(context, child!));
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

/// On short screens (a phone on its side) everything gets the compact theme, and very
/// large system font sizes are capped a little so a screen still fits its content.
class AdaptiveDensity extends StatelessWidget {
  const AdaptiveDensity({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isCompact(context)) return child;
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(textScaler: media.textScaler.clamp(maxScaleFactor: 1.15)),
      child: Theme(data: AppTheme.compact(Theme.of(context)), child: child),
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
