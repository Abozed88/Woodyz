import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:woodyz/config/env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:woodyz/app.dart';
import 'package:woodyz/core/theme/theme_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Supabase.initialize(
      url: Secrets.supabaseUrl,
      publishableKey: Secrets.supabaseAnonKey,
    );
  } catch (error, stackTrace) {
    debugPrint('Supabase initialization failed: $error\n$stackTrace');
    runApp(const StartupErrorApp());
    return;
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const MyApp(),
    ),
  );
}

class StartupErrorApp extends StatelessWidget {
  const StartupErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Unable to start Woodyz.\nPlease check your connection and try again.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
