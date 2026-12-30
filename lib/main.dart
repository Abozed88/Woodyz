import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:woodyz/config/env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:woodyz/app.dart';
import 'package:woodyz/core/theme/theme_provider.dart';

Future<void> main() async {
  Future<void> bootstrap() async {
    try {
      await Supabase.initialize(
        url: Secrets.supabaseUrl,
        publishableKey: Secrets.supabaseAnonKey,
      );
    } catch (error, stackTrace) {
      debugPrint('Supabase initialization failed: $error\n$stackTrace');
      if (Secrets.sentryDsn.isNotEmpty) {
        await Sentry.captureException(error, stackTrace: stackTrace);
      }
      runApp(const StartupErrorApp());
      return;
    }

    Widget app = ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: const MyApp(),
    );
    if (Secrets.sentryDsn.isNotEmpty) {
      app = SentryWidget(child: app);
    }
    runApp(app);
  }

  if (Secrets.sentryDsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) {
        options.dsn = Secrets.sentryDsn;
        options.environment = kReleaseMode ? 'production' : 'development';
        options.tracesSampleRate = kReleaseMode ? 0.1 : 1.0;
        // Web replay is experimental in the SDK; enabled to match mobile replay.
        // ignore: experimental_member_use
        options.replay.enableWebReplay = true;
        options.replay.sessionSampleRate = kReleaseMode ? 0.1 : 1.0;
        options.replay.onErrorSampleRate = 1.0;
      },
      appRunner: bootstrap,
    );
  } else {
    WidgetsFlutterBinding.ensureInitialized();
    await bootstrap();
  }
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
