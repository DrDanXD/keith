// Your Supabase project's address and public key.
// They are passed in at build time from env.json, so they never sit in the code:
//   flutter run --dart-define-from-file=env.json
// The Claude API key is NOT here. It lives only on the server (Supabase secret).

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_KEY');

bool get isConfigured => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
