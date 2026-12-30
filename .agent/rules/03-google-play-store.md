---
description: Google Play Store submission, Android 15/16 edge-to-edge, FCM delivery, FileProvider camera capture, signing, and R8/ProGuard rules.
---

# Google Play Store Submission Rules (`androidApp/` & `shared/src/androidMain/`)

Follow these rules for any change touching `androidApp/`, `shared/src/androidMain/`, Android manifests, resources, Gradle build configs, or Play release artifacts.

## 1. Push Notifications (FCM) & Foreground Lifecycle
- On API 26+, create and register an Android `NotificationChannel` at application startup (`NASRallyApplication`).
- In `AppFirebaseMessagingService.onMessageReceived`:
  - When `shouldAllowOutOfAppNotification(groupId)` is `true`, **actually build and post** a `NotificationCompat.Builder` notification with a `PendingIntent` launching `MainActivity`.
  - Guard `notify(...)` with the `POST_NOTIFICATIONS` permission check on API 33+.
- Track foreground/background state accurately via `ProcessLifecycleOwner` or `ActivityLifecycleCallbacks` in `NASRallyApplication` — never leave `NotificationManager.isAppInForeground` hardcoded to `true`.
- In `MainActivity`, handle `POST_NOTIFICATIONS` gracefully on resume and register the FCM token without failing silently if permission is temporarily denied.

## 2. Edge-to-Edge Display (`targetSdk = 36`)
- `MainActivity` calls `enableEdgeToEdge()`, and Android 15/16 enforces edge-to-edge.
- **Every** root screen and floating overlay must respect system bars and display cutouts:
  - Apply `Scaffold` `contentPadding`, `Modifier.systemBarsPadding()`, or `WindowInsets.safeDrawing` to `AuthView`, `OnboardingFlowContainer`, and any full-screen dialog/sheet.
  - Apply `Modifier.statusBarsPadding()` to `SubtleInAppBannerOverlay` and top-anchored banners/toasts.
- Test auth, onboarding, chat input (with IME/keyboard), and bottom navigation bars on Android 15/16 emulators.

## 3. Full-Resolution Camera Capture & FileProvider
- **Never** use `ActivityResultContracts.TakePicturePreview()` for ID verification or profile photos (it returns only a low-resolution thumbnail).
- Use `ActivityResultContracts.TakePicture()` backed by a `FileProvider` content `Uri` configured in `AndroidManifest.xml` and `res/xml/file_paths.xml`.
- Always close streams with `.use { ... }`, apply EXIF orientation correction, and downscale/compress (e.g., max 1600px) before upload.

## 4. Calendar Intents & Android Context
- In `CalendarFunctions.android.kt`, always parse `event.startDateIso` and `event.endDateIso` into epoch milliseconds and set `CalendarContract.EXTRA_EVENT_BEGIN_TIME` and `CalendarContract.EXTRA_EVENT_END_TIME`.
- Check `resolveActivity` (or catch `ActivityNotFoundException`) and show a user-facing message if no calendar app is available.
- **Never** use `Class.forName("android.app.ActivityThread")` reflection to obtain an `Application` `Context`. Always use the context initialized in `NASRallyApplication.onCreate()`.

## 5. Release Signing, R8 Minification & ProGuard
- Keep `isMinifyEnabled = true` and `isShrinkResources = true` enabled for `release` builds in `androidApp/build.gradle.kts`.
- Read release signing credentials strictly from `local.properties` or CI environment variables (`NASRALLY_KEYSTORE_PATH`, `NASRALLY_KEYSTORE_PASSWORD`, `NASRALLY_KEY_ALIAS`, `NASRALLY_KEY_PASSWORD`) — **never** hardcode secrets.
- Maintain `androidApp/proguard-rules.pro` keep rules for:
  - `kotlinx.serialization` annotated models and serializers
  - Ktor / Supabase (`io.github.jan.supabase.**`)
  - Firebase Messaging
- Verify a signed release bundle (`./gradlew :androidApp:bundleRelease`) runs cleanly after adding new `@Serializable` models, reflection-based libraries, or SDKs.
- Increment `versionCode` for every Play Console upload and keep `mapping.txt` uploaded for crash deobfuscation.

## 6. Manifest, Backup & Store Metadata
- Keep `android:label="@string/app_name"` unified as `"NAS Rally"`.
- Maintain explicit `android:dataExtractionRules` (`res/xml/data_extraction_rules.xml`) and `android:fullBackupContent` (`res/xml/backup_rules.xml`) so sensitive auth/cache data is excluded appropriately from cloud backup.
- Ensure Google Play Data Safety disclosures match actual data collected (`User-IDs` encrypted in transit, optional vs required fields, third-party AI summarization, and both in-app + web-accessible account deletion URL).
- Provide working demo credentials in Play Console App Access instructions.
