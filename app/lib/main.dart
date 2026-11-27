import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await openRepository();

  runApp(
    MultiProvider(
      providers: [
        Provider<PosRepository>.value(value: repo),
        ChangeNotifierProvider(create: (_) => OrderProvider()),
      ],
      child: const PunchItApp(),
    ),
  );
}

Future<PosRepository> openRepository() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    final repo = FirestorePosRepository(FirebaseFirestore.instance);
    await repo.start().timeout(const Duration(seconds: 10));
    return repo;
  } catch (e) {
    debugPrint('Firebase nahi chala, phone ka local data use ho raha hai: $e');
    final prefs = await SharedPreferences.getInstance();
    return MockPosRepository(store: SharedPrefsStore(prefs));
  }
}

/// Root application widget configuring Theme, Navigation & Responsive Frame.
class PunchItApp extends StatelessWidget {
  const PunchItApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PunchIt',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Wrap desktop/web window in a mobile frame layout
      builder: (context, child) {
        final media = MediaQuery.of(context);
        if (media.size.width > 500) {
          return Container(
            color: const Color(0xFF1A1A1A),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 450, maxHeight: 900),
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: child,
                ),
              ),
            ),
          );
        }
        return child!;
      },
      home: const LoginScreen(),
    );
  }
}
