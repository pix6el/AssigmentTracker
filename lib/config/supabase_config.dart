class SupabaseConfig {
  SupabaseConfig._();

  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://isluvabslyixrbhxqcsv.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_MQOk4ub1XAYF8R6wrRMaBQ_pxARb3I4',
  );

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
