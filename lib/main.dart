import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'presentation/router/app_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional .env file — if absent, app gracefully runs in Interactive Demo Mode
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    try {
      await dotenv.load(fileName: '.env.example');
    } catch (_) {}
  }

  String initialLocation = '/chat';

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
    if (Supabase.instance.client.auth.currentSession == null) {
      initialLocation = '/auth';
    }
  } else {
    final prefs = await SharedPreferences.getInstance();
    final onboardingDone = prefs.getBool('sakuchat_onboarding_done') ?? false;
    if (!onboardingDone) {
      initialLocation = '/onboarding';
    }
  }

  final router = buildAppRouter(initialLocation: initialLocation);
  runApp(ProviderScope(child: SakuChatApp(router: router)));
}

class SakuChatApp extends StatelessWidget {
  const SakuChatApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'SakuChat — Personal Finance AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
    );
  }
}
