/// Supabase configuration constants and helpers.
class SupabaseConfig {
  SupabaseConfig._();

  /// Supabase project URL loaded from --dart-define with project default fallback.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://zjffoyyfvbquwdmtpfnx.supabase.co',
  );

  /// Supabase anon / public key loaded from --dart-define with project default fallback.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InpqZmZveXlmdmJxdXdkbXRwZm54Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTU3MDQxNTcsImV4cCI6MjExMTI4MDE1N30._IlczBGzkM901Wr9KBaQ5VtxFOp8yRrjXoEJs1sJ5EA',
  );

  /// Checks whether Supabase project credentials are validly defined.
  static bool get isConfigured {
    final url = supabaseUrl.trim().toLowerCase();
    final key = supabaseAnonKey.trim().toLowerCase();

    if (url.isEmpty || key.isEmpty) {
      return false;
    }
    if (url.contains('your_supabase') || key.contains('your_supabase')) {
      return false;
    }
    return true;
  }
}
