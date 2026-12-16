import 'package:firebase_core/firebase_core.dart';

/// Configuration injected with `--dart-define` or `--dart-define-from-file`.
///
/// Nothing in this file contains credentials. Absent configuration is a
/// supported mode: the app runs with an in-memory demo repository and a
/// deterministic local AI plan generator.
class EnvConfig {
  const EnvConfig._();

  static const String promptVersion = 'noor-plan-v1';

  static String get _firebaseApiKey => const String.fromEnvironment('FIREBASE_API_KEY');
  static String get _firebaseAppId => const String.fromEnvironment('FIREBASE_APP_ID');
  static String get _firebaseProjectId => const String.fromEnvironment('FIREBASE_PROJECT_ID');
  static String get _firebaseMessagingSenderId =>
      const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static String get _firebaseAuthDomain => const String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static String get _firebaseStorageBucket =>
      const String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static String get _iosBundleId => const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

  static bool get firebaseConfigured =>
      _firebaseApiKey.isNotEmpty && _firebaseAppId.isNotEmpty && _firebaseProjectId.isNotEmpty;

  static bool get forceDemoMode =>
      const String.fromEnvironment('NOOR_DEMO_MODE').toLowerCase() == 'true';

  /// Supabase backs authentication, study data and user-owned media
  /// (avatars and recitations). Firebase remains an optional legacy fallback.
  static String get supabaseUrl => const String.fromEnvironment('SUPABASE_URL');

  /// New Supabase projects expose a publishable key (`sb_publishable_...`).
  /// Legacy anon keys are accepted as a fallback for existing projects.
  static String get supabaseKey {
    const publishable = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    if (publishable.isNotEmpty) return publishable;
    return const String.fromEnvironment('SUPABASE_ANON_KEY');
  }

  static bool get supabaseConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseKey.trim().isNotEmpty;
  static String get supabaseAvatarsBucket => const String.fromEnvironment(
        'SUPABASE_AVATARS_BUCKET',
        defaultValue: 'avatars',
      );
  static String get supabaseRecitationsBucket => const String.fromEnvironment(
        'SUPABASE_RECITATIONS_BUCKET',
        defaultValue: 'recitations',
      );

  static FirebaseOptions? get firebaseOptions {
    if (!firebaseConfigured) return null;
    return FirebaseOptions(
      apiKey: _firebaseApiKey,
      appId: _firebaseAppId,
      messagingSenderId: _firebaseMessagingSenderId,
      projectId: _firebaseProjectId,
      authDomain: _firebaseAuthDomain.isEmpty ? null : _firebaseAuthDomain,
      storageBucket: _firebaseStorageBucket.isEmpty ? null : _firebaseStorageBucket,
      iosBundleId: _iosBundleId.isEmpty ? null : _iosBundleId,
    );
  }

  static const String llmBaseUrl = String.fromEnvironment(
    'NOOR_LLM_BASE_URL',
    defaultValue: 'https://api.openai.com/v1',
  );
  static const String llmModel = String.fromEnvironment(
    'NOOR_LLM_MODEL',
    defaultValue: 'gpt-4o-mini',
  );
  static const String llmApiKey = String.fromEnvironment('NOOR_LLM_API_KEY');

  /// Groq hosts the Whisper speech-to-text model used for companion voice
  /// input. The key is injected at build/run time and is never logged.
  static String get groqApiKey => const String.fromEnvironment('NOOR_GROQ_API_KEY');
  static String get groqModel => const String.fromEnvironment(
        'NOOR_GROQ_MODEL',
        defaultValue: 'whisper-large-v3-turbo',
      );
  static String get groqBaseUrl => const String.fromEnvironment(
        'NOOR_GROQ_BASE_URL',
        defaultValue: 'https://api.groq.com/openai/v1',
      );

  static bool get groqConfigured =>
      groqApiKey.trim().isNotEmpty && groqBaseUrl.trim().isNotEmpty;

  // Compile-time environment values must be referenced as `const` expressions
  // (a runtime `String.fromEnvironment(name)` throws on the web release
  // compiler), so the supported keys are declared once here.
  static const Map<String, String> _env = {
    'NOOR_LLM_MAX_TOKENS': String.fromEnvironment('NOOR_LLM_MAX_TOKENS'),
    'NOOR_LLM_MAX_TOKENS_FIELD': String.fromEnvironment('NOOR_LLM_MAX_TOKENS_FIELD'),
    'NOOR_LLM_TEMPERATURE': String.fromEnvironment('NOOR_LLM_TEMPERATURE'),
    'NOOR_LLM_TIMEOUT_SECONDS': String.fromEnvironment('NOOR_LLM_TIMEOUT_SECONDS'),
    'NOOR_LLM_MAX_RETRIES': String.fromEnvironment('NOOR_LLM_MAX_RETRIES'),
  };

  static int _int(String name, int fallback) {
    final raw = _env[name] ?? '';
    return raw.isEmpty ? fallback : (int.tryParse(raw) ?? fallback);
  }

  static double _double(String name, double fallback) {
    final raw = _env[name] ?? '';
    return raw.isEmpty ? fallback : (double.tryParse(raw) ?? fallback);
  }

  static LlmConfig get llm => LlmConfig(
        baseUrl: llmBaseUrl,
        model: llmModel,
        apiKey: llmApiKey,
        maxTokens: _int('NOOR_LLM_MAX_TOKENS', 700),
        maxTokensField: const String.fromEnvironment(
          'NOOR_LLM_MAX_TOKENS_FIELD',
          defaultValue: 'max_tokens',
        ),
        temperature: _double('NOOR_LLM_TEMPERATURE', 0.2),
        timeoutSeconds: _int('NOOR_LLM_TIMEOUT_SECONDS', 12),
        maxRetries: _int('NOOR_LLM_MAX_RETRIES', 2),
      );
}

class LlmConfig {
  const LlmConfig({
    required this.baseUrl,
    required this.model,
    required this.apiKey,
    required this.maxTokens,
    required this.maxTokensField,
    required this.temperature,
    required this.timeoutSeconds,
    required this.maxRetries,
  });

  final String baseUrl;
  final String model;
  final String apiKey;
  final int maxTokens;
  final String maxTokensField;
  final double temperature;
  final int timeoutSeconds;
  final int maxRetries;

  bool get isConfigured => apiKey.trim().isNotEmpty && baseUrl.trim().isNotEmpty;

  Duration get timeout => Duration(seconds: timeoutSeconds < 1 ? 1 : timeoutSeconds);

  Duration backoffForAttempt(int attempt) =>
      Duration(milliseconds: 400 * (1 << (attempt > 4 ? 4 : attempt)));
}
