import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'core/notifications/reminder_service.dart';
import 'data/sources/auth_service.dart';
import 'data/sources/firestore_study_data_source.dart';
import 'data/sources/in_memory_study_data_source.dart';
import 'data/sources/preferences_store.dart';
import 'data/sources/study_remote_data_source.dart';
import 'data/sources/supabase_study_data_source.dart';

class AppBootstrap {
  const AppBootstrap({
    required this.auth,
    required this.dataSource,
    required this.preferences,
    required this.reminders,
    required this.firebaseReady,
    this.supabaseReady = false,
    this.message = '',
  });

  final AuthGateway auth;
  final StudyRemoteDataSource dataSource;
  final PreferencesStore preferences;
  final ReminderService reminders;
  final bool firebaseReady;

  /// True when Supabase initialised and can back auth, study data and media.
  final bool supabaseReady;
  final String message;
}

Future<AppBootstrap> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await PreferencesStore.load();
  final reminders = ReminderService();
  await reminders.init();
  final supabase = await _initSupabase();

  // Supabase is the primary backend: identity, study data and media storage.
  if (supabase != null && !EnvConfig.forceDemoMode) {
    return AppBootstrap(
      auth: SupabaseAuthService(supabase),
      dataSource: SupabaseStudyDataSource(supabase),
      preferences: preferences,
      reminders: reminders,
      firebaseReady: false,
      supabaseReady: true,
    );
  }

  final options = EnvConfig.firebaseOptions;
  if (EnvConfig.forceDemoMode || options == null) {
    // Keep an anonymous Supabase identity in demo mode so avatar and
    // recitation storage still work without a signed-in account.
    final storageReady = supabase != null ? await _ensureAnonymousIdentity(supabase) : false;
    return AppBootstrap(
      auth: const DemoAuthService(),
      dataSource: InMemoryStudyDataSource(),
      preferences: preferences,
      reminders: reminders,
      firebaseReady: false,
      supabaseReady: storageReady,
      message: options == null
          ? 'Backend config not found — running in offline demo mode.'
          : 'Demo mode requested by configuration.',
    );
  }

  try {
    await Firebase.initializeApp(options: options);
    final firestore = FirebaseFirestore.instance;
    await FirestoreStudyDataSource.configurePersistence(firestore);
    return AppBootstrap(
      auth: FirebaseAuthService(FirebaseAuth.instance),
      dataSource: FirestoreStudyDataSource(firestore),
      preferences: preferences,
      reminders: reminders,
      firebaseReady: true,
      supabaseReady: supabase != null,
    );
  } on Object catch (error) {
    return AppBootstrap(
      auth: const DemoAuthService(),
      dataSource: InMemoryStudyDataSource(),
      preferences: preferences,
      reminders: reminders,
      firebaseReady: false,
      supabaseReady: false,
      message: 'Firebase unavailable ($error) — running in offline demo mode.',
    );
  }
}

/// Initialises Supabase when the URL and key are configured. Does not sign in:
/// the auth screen owns the session in the Supabase-backed flow.
Future<SupabaseClient?> _initSupabase() async {
  if (!EnvConfig.supabaseConfigured) return null;
  try {
    if (!_supabaseInitialized()) {
      await Supabase.initialize(
        url: EnvConfig.supabaseUrl,
        publishableKey: EnvConfig.supabaseKey,
      );
    }
    return Supabase.instance.client;
  } on Object catch (_) {
    return null;
  }
}

Future<bool> _ensureAnonymousIdentity(SupabaseClient client) async {
  try {
    final auth = client.auth;
    if (auth.currentUser == null) {
      await auth.signInAnonymously();
    }
    return auth.currentUser != null;
  } on Object catch (_) {
    return false;
  }
}

bool _supabaseInitialized() {
  try {
    return Supabase.instance.isInitialized;
  } on Object {
    return false;
  }
}
