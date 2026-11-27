/// Build-time configuration. Only the public (anon) key lives here.
/// Override in CI with: --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
class Env {
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://idbqhzvezfqzgiusfrdl.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_-vWJLsypMSzq9IcJml-63A_gh-11l0I',
  );
}
