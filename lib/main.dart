import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_theme.dart';
import 'views/home_view.dart';
import 'views/welcome_view.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const HighFiveApp());
}

class HighFiveApp extends StatelessWidget {
  const HighFiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'High Five',
      theme: temaHighFive(),
      home: const SessionGate(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final _authState = FirebaseAuth.instance.authStateChanges();

  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _startAnonymousSession() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await FirebaseAuth.instance.signInAnonymously();
      // Firebase actualizará authStateChanges y SessionGate mostrará HomeView.
    } catch (_) {
      setState(() {
        _errorMessage =
        'No pudimos iniciar la sesión. Revisa tu conexión e inténtalo de nuevo.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authState,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('No pudimos comprobar tu sesión.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _startAnonymousSession,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.data != null) {
          return const HomeView();
        }

        return WelcomeView(
          onGetStarted: _startAnonymousSession,
          isLoading: _isLoading,
          errorMessage: _errorMessage,
        );
      },
    );
  }
}