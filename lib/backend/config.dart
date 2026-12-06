/// Backend is optional. Build with
///   --dart-define=SUPABASE_URL=https://REF.supabase.co --dart-define=SUPABASE_ANON_KEY=PUBLISHABLE_KEY
/// to use the Supabase table `ShikkhaLoy` + bucket `shikkhaloy-avatars`; without them the app runs on in-memory sample data.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
bool get backendConfigured => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

const tableName = 'ShikkhaLoy';
const avatarBucket = 'shikkhaloy-avatars';
