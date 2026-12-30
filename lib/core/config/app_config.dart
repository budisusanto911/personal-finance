import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConfig {
  static String get supabaseUrl {
    const fromDefine = String.fromEnvironment('SUPABASE_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    return dotenv.maybeGet('SUPABASE_URL')?.trim() ?? '';
  }

  static String get supabaseAnonKey {
    const fromDefine = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (fromDefine.isNotEmpty) return fromDefine;
    return dotenv.maybeGet('SUPABASE_ANON_KEY')?.trim() ?? '';
  }

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static String get revenueCatApiKey {
    const fromDefine = String.fromEnvironment('REVENUECAT_API_KEY');
    if (fromDefine.isNotEmpty) return fromDefine;
    return dotenv.maybeGet('REVENUECAT_API_KEY')?.trim() ?? '';
  }

  static bool get isBillingConfigured => revenueCatApiKey.isNotEmpty;
}
