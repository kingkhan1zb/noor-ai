# Release checklist (Play Store)

The app is feature-complete; this file tracks the remaining release work that needs
owner credentials. Nothing here is automated yet.

## 1. Signing

1. Create an upload keystore (keep it out of the repo):
   ```powershell
   keytool -genkey -v -keystore %USERPROFILE%\noor-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Add `android/key.properties` (git-ignored):
   ```
   storePassword=...
   keyPassword=...
   keyAlias=upload
   storeFile=C:/Users/<you>/noor-upload.jks
   ```
3. In `android/app/build.gradle.kts`, load `key.properties` and use it for
   `signingConfigs.release` instead of the debug keystore.

## 2. Build the bundle

```powershell
flutter build appbundle --release --dart-define-from-file=.env
# output: build\app\outputs\bundle\release\app-release.aab
```

## 3. Store listing

- App name: Noor AI
- Short/full description, category (Education / Lifestyle)
- Screenshots (phone + 7"/10" tablet), feature graphic 1024x500, app icon 512x512
- Privacy policy URL (the in-app text lives in `lib/presentation/screens/about/privacy_screen.dart`)
- Data safety form: account data (email), user content (study data, recordings, avatars),
  all stored in Supabase; no ads, no tracking; deletion via Profile -> Delete account.
- Content rating questionnaire.

## 4. Before uploading

- [ ] Version bump in `pubspec.yaml`
- [ ] `flutter analyze` and `flutter test --exclude-tags golden` green
- [ ] Smoke test on a real device against production Supabase
- [ ] `SUPABASE_URL` / publishable key and the SMTP settings are production values
- [ ] Edge Functions deployed (`delete-account`)
- [ ] SQL migrations 001-004 applied
