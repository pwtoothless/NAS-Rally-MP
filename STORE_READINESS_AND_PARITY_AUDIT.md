# NASRally Universal — Full Feature Parity & App Store / Google Play Readiness Audit

This document details every code, configuration, policy, UX, and architectural change required across **all platforms** (**iOS SwiftUI**, **Android Compose**, **Desktop JVM Compose**, **Web Wasm/JS Compose**, and **Supabase Backend**) to achieve:
1. **Full cross-platform feature parity**, and
2. **A high probability of acceptance on both the Apple App Store and Google Play Store**.

---

## 1. Executive Summary & Risk Assessment

| Area | Current Status | Risk Level |
| :--- | :--- | :--- |
| **Apple App Store Readiness** | Multiple hard blockers (NSFW easter egg in `Admin.swift`, broken iOS logout/account-deletion navigation, 1024×1024 app icon alpha channel, missing `aps-environment` push entitlement, missing `PrivacyInfo.xcprivacy`, missing UGC report/block moderation, missing in-app Privacy Policy link, unused/beta Firebase SDKs, exposed `Test User` button). | **CRITICAL (Guaranteed Rejection as-is)** |
| **Google Play Store Readiness** | Multiple blockers & functional failures (background FCM notifications never build/display a system notification, `isAppInForeground` never updates on lifecycle events, missing UGC report/block moderation, missing in-app Privacy Policy link, edge-to-edge UI overlaps status/nav bars on auth/onboarding, low-res thumbnail camera for ID capture, `release` minification/signing unconfigured, exposed `Test User` button). | **CRITICAL (High Rejection / Broken Core Flows)** |
| **Privacy & Legal Compliance** | `privacy-policy.md` contains inaccurate generated boilerplate (claims location tracking, SMS marketing, cookies/web beacons) and is not linked in the app; `Models.kt`/`Objects.swift` contain unused raw credit card/CVV models (`sensitiveInfo`). | **HIGH** |
| **Cross-Platform Feature Parity** | Core flows exist on all targets, but significant parity gaps remain (no profile photo upload on any platform, no AI summary/calendar export/attendee count/in-app banner on Web/Desktop, no rally logo upload or date picker or delete confirmation in KMP `AdminView.kt`, `ActiveChatTracker` never wired on iOS or Web, `Admin` users cannot navigate inside iOS `SettingsView`). | **HIGH** |

---

## 2. Critical Store Acceptance Blockers (Must Fix Before Submission)

### 2.1 Cross-Platform Policy, Legal & Security Blockers (Both Stores)

1. **Add User-Generated Content (UGC) Moderation — Report, Block & Filter (Apple Guideline 1.2 & Google Play UGC Policy)**
   - **Why it blocks:** The app features real-time group chat (`Chat.swift`, `ChatView.kt`, `WebAppView.kt`) and public user profiles (`bio`, `insta_handle`, `car_model`, `name`). Both Apple and Google **strictly reject** chat/social apps lacking UGC safeguards.
   - **Required changes:**
     - Add a **Report Message** and **Report User** action (e.g., long-press / context menu on `MessageBubble` and inside `UserProfileDetailSheet` / `UserProfileSheetDialog`) backed by a `reports` table in Supabase.
     - Add a **Block User** mechanism (stored in Supabase e.g. `blocked_users` or local + backend filter) that immediately hides all messages and profile details from blocked users for the blocking user.
     - Add **Admin Content Moderation** (ability for Admins to delete offending messages from `messages` and suspend/ban abusive users in `AdminView.kt` / `Admin.swift`).
     - Add basic **profanity / objectionable content filtering** (client-side and/or database trigger/Edge Function).
     - Ensure `TOSView` (`Onboarding.swift` & `OnboardingViews.kt`) explicitly states zero tolerance for objectionable content and abusive users (already partially present, reinforce with clear reporting/contact info).

2. **Add In-App Privacy Policy Links & Rewrite Inaccurate Boilerplate (`privacy-policy.md`)**
   - **Why it blocks:** Apple Guideline 5.1.1(i) and Google Play Policy require an accessible Privacy Policy link **inside the app** (before/at account creation and in Settings) matching the store listing URL. Furthermore, `privacy-policy.md` currently makes false claims.
   - **Required changes:**
     - Fix `privacy-policy.md`:
       - Remove `"Information regarding Your location"` (the app does not request or collect GPS/location).
       - Remove the entire `"Text Messages Privacy Notice"` section (SMS OTP/marketing is not implemented).
       - Remove or scope `"Cookies and Web Beacons"` accurately (only local storage/session tokens are used; native mobile apps do not use web beacons).
       - Fix the `"Last updated: December 24, 2026"` date and duplicated sentence `"while respecting privacy principles.Website analytics data..."`.
       - **Accurately disclose** everything the app *actually* collects: email, name, phone number, Instagram handle, car model, bio, profile picture, **government-issued ID photo**, chat messages & read receipts, FCM/APNs push tokens, and **third-party AI processing** via the `ai-summarization` Edge Function.
     - Host the Privacy Policy at a stable HTTPS URL (e.g., `https://web-nas-rally.mayflower-paradise.us/privacy-policy` or `https://nasrally.com/privacy`).
     - Add clickable **"Privacy Policy"** and **"Terms of Service"** links on `LoginView` / `SignupView` / `AuthView` / `WebAuthView` AND in `SettingsView` / `Settings.swift` / `WebSettingsView`.

3. **Remove Raw Credit Card / CVV Models (`sensitiveInfo`)**
   - **Files:** `shared/src/commonMain/kotlin/com/nasrally/nasrally/Models.kt` (`SensitiveInfoRow`), `shared/src/commonMain/kotlin/com/nasrally/nasrally/SupabaseClient.kt` (`loadSensitiveInfo`, `saveSensitiveInfo`), `iosApp/iosApp/Background Stuff/Objects.swift` (`SensitiveInfoRow`).
   - **Why it blocks:** Storing raw credit card numbers (`ccn`), CVV (`cvv`), and expiration dates (`exp`) in a database table violates PCI-DSS and triggers immediate security/financial compliance rejection.
   - **Required changes:** Delete `SensitiveInfoRow`, `loadSensitiveInfo`, `saveSensitiveInfo`, and drop the `sensitiveInfo` table in Supabase. If payments for `event_cost` are added later, use a PCI-compliant processor (Stripe / Apple Pay / Google Play Billing as applicable to physical events).

4. **Hide or Remove the `"Test User"` Bypass Button in Release Builds**
   - **Files:** `iosApp/iosApp/Menus/Login-Signup.swift` (line 68), `shared/src/commonMain/kotlin/com/nasrally/nasrally/views/AuthView.kt` (line 214), `shared/src/commonMain/kotlin/com/nasrally/nasrally/web/WebAppView.kt` (line 440).
   - **Why it blocks:** Visible debug/bypass login buttons (`"Test User"`) fail Apple Guideline 2.1/2.2 (App Completeness / unfinished or beta UI) and confuse reviewers (especially since rallies, chat, and AI summary are disabled for `Test User`).
   - **Required changes:** Wrap the `"Test User"` button in `#if DEBUG` on iOS and a build-config debug flag on KMP/Android, and provide dedicated **demo reviewer credentials** (email + password) in App Store Connect and Google Play Console review notes.

5. **Fix `deleteUserAccount` Fallback Typo & Ensure Complete Account Deletion Compliance (Guideline 5.1.1(v))**
   - **Files:** `shared/src/commonMain/kotlin/com/nasrally/nasrally/SupabaseClient.kt` (line 240), `iosApp/iosApp/Background Stuff/Supabase.swift` (line 39).
   - **Bugs found:**
     - Both fallback updates write `"privligeLevel"` instead of the actual DB column `"privilege_level"`.
     - Neither client deletes user storage objects (`Profile Pictures/<ID>/images/profile.jpg`, `User-IDs/<ID>/userid.png`), `device_tokens` rows, or local caches (`UserDefaults` / `LocalCache` / `LocalDiskCache`) when deleting an account.
     - Apple Guideline 5.1.1(v) scrutinizes apps that say "profile record will be retained" while only deleting auth credentials. Verify what legal retention is truly required (e.g., retain only `signed_waivers` / legal audit proof if required by law, while **scrubbing/deleting** PII in `profiles`, `User-IDs`, `Profile Pictures`, `device_tokens`, `rally_requests`, and `group_members` inside `delete_user_account` RPC).

6. **Verify Server-Side Row-Level Security (RLS) in Supabase**
   - Currently, admin privilege checks (`person.privligeLevel == "Admin"`) and ID document access (`getCachedUserIDImageData`) are gated in client code. Ensure Supabase RLS policies strictly enforce:
     - Only `privilege_level = 'Admin'` can read other users' `User-IDs` storage objects, update `privilege_level`, insert/update/delete `rallies`, `groups`, `waivers`, or call `delete_user_account` on another user.
     - Users can only read/write their own `device_tokens`, `rally_requests`, `signed_waivers`, and messages in groups they belong to (`group_members`).

---

### 2.2 Apple App Store Specific Blockers (`iosApp/`)

1. **Remove Profane Variable Names & Eggplant Emoji Easter Egg (`iosApp/iosApp/Menus/Admin.swift`)**
   - **Exact location:** `Admin.swift` lines 11–12 (`var penisChance = Int.random(in: 1..<11)`, `let eggplantEmoji = "🍆"`) and lines 73–88 (renders `🍆` next to `"Admin Dashboard"` 10% of the time).
   - **Action:** Delete `penisChance`, `eggplantEmoji`, and the conditional `Text` completely.

2. **Fix Broken Logout & Account Deletion UI State Transition (`iOSApp.swift`, `ContentView.swift`, `Settings.swift`)**
   - **Exact bug:** `iOSApp` holds `@State private var personInfo: PersonInfo? = nil` and passes a non-optional `Binding<PersonInfo>` to `ContentView`. In `Settings.swift`, `logout(person:)` calls `supabase.auth.signOut()` asynchronously (and returns early for `person.isTestUser`), **never resetting `personInfo = nil`**. As a result, tapping **Logout** or **Delete Account** leaves the user trapped inside `ContentView` with no transition back to `LoginView`!
   - **Action:** Pass an `onLogout: () -> Void` closure (or optional `Binding<PersonInfo?>`) from `iOSApp` -> `ContentView` -> `SettingsView` so both Logout and Delete Account await `deleteUserAccount` / `signOut()`, clear local caches (`UserDefaults`, `CacheManager`, `MemoryImageCache`), and set `personInfo = nil` on `@MainActor`.

3. **Remove Alpha Channel from 1024×1024 App Icon (`iosApp/iosApp/Assets.xcassets/AppIcon.appiconset/`)**
   - **Verified state:** `NAS Rally-iOS-Default-1024x1024@1x.png` is `1024x1024` with **`hasAlpha: yes`**. App Store Connect automatically rejects binaries whose 1024×1024 iOS icon contains transparency/alpha.
   - **Action:** Export an opaque RGB PNG (`hasAlpha: no`) for the 1024×1024 icon, and verify `Contents.json` dark/tinted variants are properly designed (or remove the duplicate `dark`/`tinted` entries if using a single standard icon).

4. **Add Push Notifications Entitlement (`aps-environment`) (`iosApp/iosApp.xcodeproj/project.pbxproj`)**
   - **Verified state:** `Info.plist` sets `UIBackgroundModes` -> `remote-notification`, and `iOSApp.swift` registers for APNs + Firebase Messaging, **but no `.entitlements` file or `CODE_SIGN_ENTITLEMENTS` exists in `project.pbxproj`**.
   - **Action:** Create `iosApp/iosApp/iosApp.entitlements` with `aps-environment` (`development` / `production`, managed automatically by Xcode signing) and set `CODE_SIGN_ENTITLEMENTS` in Debug & Release build configurations in `project.pbxproj`. Also ensure the Push Notifications capability is enabled on the App ID `com.nasrally.nasrally` in Apple Developer Portal and APNs key is uploaded to Firebase.

5. **Fix Camera Purpose String & Add Missing Photo Library Purpose String (`project.pbxproj` / `Info.plist`)**
   - **Verified state:**
     - `INFOPLIST_KEY_NSCameraUsageDescription` is `"Take and Send Pictures"`, which is vague and inaccurate (camera is used for government ID verification, not sending pictures).
     - `NSPhotoLibraryUsageDescription` (`INFOPLIST_KEY_NSPhotoLibraryUsageDescription`) is **missing**, even though `Sensitive Info.swift` uses `UIImagePickerController` with `.photoLibrary` (and `Profile.swift` will need photo access for profile pictures).
   - **Action:**
     - Update `INFOPLIST_KEY_NSCameraUsageDescription` to a clear, specific explanation, e.g.: `"NAS Rally uses your camera to capture a photo of your driver's license or government-issued ID for rally registration verification."`
     - Add `INFOPLIST_KEY_NSPhotoLibraryUsageDescription` (e.g., `"NAS Rally accesses your photo library so you can select a profile photo or upload your ID document for rally registration."`).
     - In `CalendarManager.swift`, `requestWriteOnlyAccessToEvents` is used with a `requestFullAccessToEvents` fallback; keep write-only only (and remove the full-access fallback unless reading events is needed) so Apple doesn't question why full calendar read access is requested.

6. **Add Apple Privacy Manifest (`PrivacyInfo.xcprivacy`)**
   - **Verified state:** No `PrivacyInfo.xcprivacy` exists in `iosApp`. The app uses `UserDefaults` (`Home.swift`, `ChatViewModel.swift`, `LocalCache.ios.kt`) and file modification timestamps (`CacheManager.swift` line 67 `.modificationDate`), both of which are Apple Required Reason APIs.
   - **Action:** Add `PrivacyInfo.xcprivacy` to the `iosApp` target declaring:
     - `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`)
     - `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1` / `DDA9.1`)
     - Accurate `NSPrivacyCollectedDataTypes` matching your App Store Connect Privacy Nutrition Label.

7. **Remove Unused & Beta Firebase SPM Products (`iosApp/iosApp.xcodeproj/project.pbxproj`)**
   - **Verified state:** `project.pbxproj` links 19 Firebase libraries into `iosApp`, including `FirebaseAnalytics`, `FirebaseAppDistribution-Beta`, `FirebaseInAppMessaging-Beta`, `FirebasePerformance`, `FirebaseAuth`, `FirebaseFirestore`, `FirebaseDatabase`, `FirebaseStorage`, `FirebaseFunctions`, `FirebaseRemoteConfig`, `FirebaseAppCheck`. Only `FirebaseCore` and `FirebaseMessaging` are imported in Swift.
   - **Action:** Remove all unused Firebase package products (especially `FirebaseAnalytics` and `*-Beta` SDKs) from `iosApp` target Frameworks, keeping only `FirebaseCore` and `FirebaseMessaging`. This avoids binary bloat, unintended analytics/tracking disclosures, and Beta-SDK rejection risks.

8. **Fix `Config.xcconfig` Bundle ID Conflict & Add Export Compliance Key (`Config.xcconfig`, `Info.plist`, `project.pbxproj`)**
   - **Verified state:** `Config.xcconfig` has `TEAM_ID=` (empty) and `PRODUCT_BUNDLE_IDENTIFIER=com.nasrally.nasrally.NASRally$(TEAM_ID)`, conflicting with `project.pbxproj` (`com.nasrally.nasrally` and `DEVELOPMENT_TEAM = K8LZ9X4DR7`) and `GoogleService-Info.plist` (`com.nasrally.nasrally`).
   - **Action:** Align `Config.xcconfig` to `PRODUCT_BUNDLE_IDENTIFIER=com.nasrally.nasrally` and `TEAM_ID=K8LZ9X4DR7` (or remove the conflicting overrides), set `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` cleanly on the target, and add `<key>ITSAppUsesNonExemptEncryption</key><false/>` to `Info.plist` (if only standard HTTPS/TLS is used).

9. **Fix Admin Settings Navigation Bug (`iosApp/iosApp/Menus/Settings.swift`)**
   - **Exact bug:** `SettingsView` has an `if (person.privligeLevel != "Admin")` branch wrapped in `NavigationStack`, and an `else` branch (for Admins!) with **no `NavigationStack`**. For Admin users, tapping `Profile` or `ID` (`NavigationLink`) does nothing!
   - **Action:** Deduplicate `SettingsView` into a single `NavigationStack` view for all users.

10. **Verify iPad Support & Orientation Layout (`project.pbxproj`)**
    - **Verified state:** `TARGETED_DEVICE_FAMILY = "1,2"` (iPhone + iPad), iPad orientations are landscape-only (`UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight`), iPhone is portrait-only.
    - **Action:** Apple tests iPad apps at full screen and split/all orientations unless `UIRequiresFullScreen = YES` is set. Either enable all 4 iPad orientations (and test every screen/sheet on iPad Simulator) or target iPhone-only (`TARGETED_DEVICE_FAMILY = "1"`) if iPad is not yet supported.

---

### 2.3 Google Play Store Specific Blockers (`androidApp/` & `shared/src/androidMain/`)

1. **Fix Broken Android Background Push Notifications & Foreground Tracking (`AppFirebaseMessagingService.kt`, `MainActivity.kt`)**
   - **Exact bugs:**
     - In `AppFirebaseMessagingService.kt` (lines 60–64), when `shouldAllowOutOfAppNotification(groupId)` returns `true`, `onMessageReceived` simply finishes without creating a `NotificationChannel` or posting a `NotificationCompat.Builder` notification! Data-only FCM messages from `supabase_fcm_notifications.sql` will **never display** in the Android status bar.
     - `NotificationManager.isAppInForeground` defaults to `true` and is **never updated** when Android moves to the background or foreground! Background messages therefore route into the in-app banner accumulator instead of system notifications.
   - **Action:**
     - Create an Android `NotificationChannel` (API 26+) on app startup.
     - In `AppFirebaseMessagingService.onMessageReceived`, build and post a `NotificationCompat` notification with a `PendingIntent` launching `MainActivity` (handling `POST_NOTIFICATIONS` permission check on API 33+).
     - Track foreground/background state accurately via `ProcessLifecycleOwner` (from `androidx.lifecycle:lifecycle-process`) or `ActivityLifecycleCallbacks` in a custom `Application` class, updating `NotificationManager.isAppInForeground`.
     - In `MainActivity.kt`, call `fetchFCMToken()` even if `POST_NOTIFICATIONS` isn't granted immediately (or explain why notifications are helpful before prompting), and re-check permission cleanly on resume.

2. **Fix Edge-to-Edge Status Bar & Navigation Bar Overlap (`MainActivity.kt`, `App.kt`, `AuthView.kt`, `OnboardingViews.kt`)**
   - **Exact bug:** `MainActivity.kt` calls `enableEdgeToEdge()`, and `targetSdk = 36` enforces edge-to-edge on Android 15/16. While `ContentView` uses `Scaffold` (which consumes `contentPadding`), `AuthView`, `OnboardingFlowContainer` (`TOSView`, `OnboardingView`, `IDPromptView`, `IDView`), and `SubtleInAppBannerOverlay` (in `App.kt`, which uses `padding(top = 16.dp)` without `statusBarsPadding()`) draw directly inside `Surface(Modifier.fillMaxSize())` and overlap system bars/camera cutouts.
   - **Action:** Apply `Modifier.systemBarsPadding()` (or wrap root screens in `Scaffold` / `WindowInsets.safeDrawing`) in `AuthView`, `OnboardingFlowContainer`, and `SubtleInAppBannerOverlay` (`Modifier.statusBarsPadding()`).

3. **Fix Low-Resolution Camera Capture for ID Verification (`shared/src/androidMain/.../ImagePicker.android.kt`)**
   - **Exact bug:** `ImageSource.CAMERA` uses `ActivityResultContracts.TakePicturePreview()`, which returns a tiny **thumbnail `Bitmap`** (~100–200px) rather than a full-resolution image. Government ID text cannot be read from a thumbnail, breaking a core feature during Play review.
   - **Action:** Replace `TakePicturePreview()` with `ActivityResultContracts.TakePicture()` backed by a `FileProvider` temporary content `Uri` (add `<provider>` in `AndroidManifest.xml` + `file_paths.xml`), and ensure `context.contentResolver.openInputStream(uri)` is wrapped in `.use { ... }` with proper EXIF rotation handling and image downscaling/JPEG-or-PNG compression (e.g., max 1600px) to avoid `OutOfMemoryError` and oversized uploads.

4. **Fix Android `CalendarManager` Missing Event Dates & Reflection (`CalendarFunctions.android.kt`)**
   - **Exact bug:** `CalendarFunctions.android.kt` sets `TITLE` and `DESCRIPTION` on `Intent(Intent.ACTION_INSERT)` **but never sets `CalendarContract.EXTRA_EVENT_BEGIN_TIME` or `CalendarContract.EXTRA_EVENT_END_TIME`**, uses fragile `ActivityThread` reflection, and silently swallows errors if no calendar app handles the intent.
   - **Action:** Parse `event.startDateIso` and `event.endDateIso` into epoch milliseconds and attach `EXTRA_EVENT_BEGIN_TIME` and `EXTRA_EVENT_END_TIME`. Initialize an Android `Context` provider in `Application.onCreate()` (or `Startup` library) instead of `Class.forName("android.app.ActivityThread")`, and show a fallback/toast if `resolveActivity` fails.

5. **Replace `ActivityThread` Reflection in `LocalCache.android.kt` & `LocalDiskCache.android.kt`**
   - Both rely on `Class.forName("android.app.ActivityThread").getMethod("currentApplication")`. Replace with a clean `Application` context holder initialized at app startup so R8/hidden-API restrictions on Android 15/16 never cause silent fallbacks to temp/Java prefs.

6. **Configure Release Signing, R8 Minification & ProGuard Rules (`androidApp/build.gradle.kts`, `androidApp/proguard-rules.pro`)**
   - **Verified state:** `release` has `isMinifyEnabled = false`, `proguard-rules.pro` has all rules commented out, no `signingConfigs.release` exists, and `versionCode = 1` / `versionName = "1.0"`.
   - **Action:**
     - Configure `signingConfigs.create("release")` reading keystore path/passwords from `local.properties` or CI environment variables (never hardcode secrets).
     - Enable `isMinifyEnabled = true` and `isShrinkResources = true` for `release`, and add ProGuard keep rules for `kotlinx.serialization`, Ktor, Supabase (`io.github.jan.supabase.**`), and Firebase so R8 does not strip serialized models.
     - Increment `versionCode` for every Play Console upload.
     - Add explicit `android:dataExtractionRules` / `android:fullBackupContent` in `AndroidManifest.xml` (exclude `nasrally_cache` / auth tokens if needed) and unify app name (`android:label="@string/app_name"` -> `"NAS Rally"`).

---

## 3. Full Cross-Platform Feature Parity Matrix

| Feature | iOS (`iosApp`) | Android (`androidApp` + `shared`) | Desktop (`desktopApp` + `shared`) | Web (`webApp` + `shared`) |
| :--- | :--- | :--- | :--- | :--- |
| **Login & Signup** | Yes | Yes | Yes (`WebAuthView`) | Yes (`WebAuthView`) |
| **Password Reset ("Forgot Password")** | **Missing** | **Missing** | **Missing** | **Missing** |
| **Email Verification Handling** | Partial (assumes instant session) | Partial (assumes instant session) | Partial | Partial |
| **Privacy Policy & Terms Links** | TOS in onboarding only; **No Privacy Policy link** | TOS in onboarding only; **No Privacy Policy link** | TOS in onboarding only; **No Privacy Policy link** | TOS in onboarding only; **No Privacy Policy link** |
| **Profile Photo Upload** | **Missing** (unused `imageSelection` state) | **Missing** | **Missing** | **Missing** |
| **Home Greeting & Profile Card** | Yes (no metrics) | Yes (no metrics) | Yes (+ 3 metric cards) | Yes (+ 3 metric cards) |
| **AI Notification Summary** | Yes (**6h** TTL, Beta disclaimer, no cooldown toast) | Yes (**24h** TTL, missing Beta disclaimer, has cooldown Snackbar) | **Missing** (`WebHomeView` omits it) | **Missing** (`WebHomeView` omits it) |
| **Rallies List & Detail** | Yes (Join button **not disabled** when already joined) | Yes | Yes | Yes (**Missing attendee count**) |
| **Calendar Export** | Yes (`EventKit`, no success/error toast) | Partial (missing start/end timestamps) | **Missing in `WebRalliesView`** (backend `.ics` launcher exists) | **Missing in `WebRalliesView`** (backend `.ics` download exists) |
| **Real-Time Group Chat & Read Receipts** | Yes (**Bug:** `ChatViewModel` recreated on re-render; `ActiveChatTracker` never set) | Yes (**Missing** "Load Older" pagination trigger) | Yes (**Missing** `ActiveChatTracker`; `Key.Enter` double-event risk) | Yes (**Missing** `ActiveChatTracker`; `Key.Enter` double-event risk) |
| **In-App Notification Banner** | Yes (threshold 10 msgs) | Yes (threshold 10 msgs) | **Missing** in `WebContentView` | **Missing** in `WebContentView` |
| **Out-of-App Push Notifications** | Partial (missing `aps-environment` entitlement) | **Broken** (`onMessageReceived` doesn't build notification; `isAppInForeground` never updates) | N/A (or desktop/web notifications missing) | N/A (or Web Push missing) |
| **UGC Report / Block / Moderation** | **Missing** | **Missing** | **Missing** | **Missing** |
| **Digital Waivers (`Pending` / `Signed`)** | Yes (tab typo `"Wavers"`, pull-to-refresh) | Yes (tab typo `"Wavers"`, no `isTestUser` guard, no refresh) | Yes (no `isTestUser` guard, no refresh) | Yes (no `isTestUser` guard, no refresh) |
| **ID Verification Upload** | Yes (camera + library, no `isTestUser` guard) | Partial (camera uses thumbnail `TakePicturePreview`) | Partial ("Take Photo" opens file picker; no `isTestUser` guard) | Partial (slow CSV byte string in Wasm; no `isTestUser` guard) |
| **Theme Selector (`Auto`/`Blue`/`Red`)** | Yes | Yes | Yes (sidebar dropdown) | Yes (sidebar dropdown) |
| **Logout & Account Deletion** | **Broken** (doesn't return to `LoginView`) | Works (fallback column typo `privligeLevel`) | Works (fallback column typo; dangerous unlabeled icon next to Logout) | Works (fallback column typo; dangerous unlabeled icon next to Logout) |
| **Admin: Users & ID Inspection** | Yes (unrotated ID, **has NSFW easter egg**) | Yes (**rotates ID 90° unnecessarily**) | Yes (**rotates ID 90° unnecessarily**) | Yes (**rotates ID 90° unnecessarily**) |
| **Admin: Create/Edit Rally + Logo Upload** | Yes (Photo Picker + URL + uploads to `RallyLogos` + `DatePicker`) | Partial (**no image upload**, text-only dates, **no delete confirmation**) | Partial (**no image upload**, text-only dates, **no delete confirmation**) | Partial (**no image upload**, text-only dates, **no delete confirmation**) |
| **Admin: Roles & Approvals** | Yes (`PermissionsTab` shows `"Removed"` users) | Yes (`RolesTab` shows `"Removed"` users) | Yes (`RolesTab` shows `"Removed"` users) | Yes (`RolesTab` shows `"Removed"` users) |

---

## 4. Detailed Feature Parity & Bug-Fix Checklist

### 4.1 Authentication & Onboarding
- [ ] **Add "Forgot Password" flow** across `Login-Signup.swift`, `AuthView.kt`, and `WebAppView.kt` (`WebLoginForm`) using Supabase `resetPasswordForEmail` + deep-link / OTP handling.
- [ ] **Handle email confirmation states on Signup:** In `Supabase.swift` (`signup`) and `SupabaseClient.kt` (`signup`), handle the case where `signUp` succeeds with email confirmation enabled (user created, session null) and show a clear `"Check your email to confirm your account"` message instead of failing with `"user session is null"`.
- [ ] **Fix `Test User` missing guards:** Add `isTestUser` early-return / empty-state guards to:
  - `WaversView.kt` (`WaversView` + `WebWaiversView`) and `Wavers.swift` (`WaversView`)
  - `AdminView.kt` (`AdminView`)
  - `Chat.swift` (`ChatView.fetchJoinedRallies`) and `WebChatView` (`WebAppView.kt`)
  - `IDView.kt` and `Sensitive Info.swift` (`IDView.uploadAndSaveID`)
- [ ] **Standardize `AuthError` user-friendly messages** across KMP (`SupabaseClient.kt`) and iOS (`Supabase.swift`) instead of exposing raw technical exceptions to end users.
- [ ] **Onboarding input validation & optional indicators:** Mark optional fields (`Instagram Handle`, `Car Model`, `Bio`, `Phone Number`) clearly on `OnboardingView` (`Onboarding.swift` & `OnboardingViews.kt`) and validate `First Name` / `Last Name` if required.

### 4.2 Profile & Media
- [ ] **Implement Profile Picture upload on ALL platforms:**
  - `Profile.swift` (wire up `PhotosPicker` using the already-declared `imageSelection` state, upload JPEG to `Profile Pictures/<UPPERCASE_UUID>/images/profile.jpg`, and call `invalidateCachedProfileImage(for: person.id)`).
  - `ProfileView.kt` (use `rememberImagePicker`, upload to `Profile Pictures/<UPPERCASE_UUID>/images/profile.jpg`, and call `invalidateCachedProfileImage(person.id)`).
- [ ] **Compress & resize uploaded images** (both Profile Pictures and `User-IDs`) before uploading (e.g., max 1600px dimension, JPEG quality 0.85 or compressed PNG) so mobile uploads don't fail or consume excessive memory/bandwidth.
- [ ] **Add TTL to Profile Picture cache** (`getCachedProfileImageData` in `Supabase.swift` and `getCachedProfileImageBitmap` in `SupabaseClient.kt`): currently profile photos are cached forever unless explicitly invalidated, so users never see updates to other members' avatars. Add a reasonable TTL (e.g., 24 hours).

### 4.3 Home Dashboard & AI Summary
- [ ] **Add AI Notification Summary card to `WebHomeView` (`WebAppView.kt`)** (with shimmer/loading state, manual refresh button, 30-min cooldown message, and AI disclaimer) to achieve parity with iOS and Android.
- [ ] **Unify AI Summary TTL & Disclaimers:**
  - Align auto-refresh TTL between `HomeView.kt` (currently 24 hours) and `Home.swift` (currently 6 hours).
  - Add `"Beta"` and `"This is AI and it may make mistakes"` disclaimer to `HomeView.kt` (and `WebHomeView`).
  - Surface a user-facing banner/toast in `Home.swift` when the 30-minute manual refresh cooldown is active (currently only `print(...)` to console).
  - Remove `.replacingOccurrences(of: "\"", with: "")` workaround or apply consistently if `userMetadata["name"]` in `SupabaseClient.kt` can include JSON quotes (`user.userMetadata?.get("name")?.jsonPrimitive?.contentOrNull` instead of `.toString()`!). **Note:** In `SupabaseClient.kt` lines 59 and 159, `user.userMetadata?.get("name")?.toString()` returns a quoted JSON string like `"\"John\""`! Use `.jsonPrimitive.contentOrNull`!

### 4.4 Rallies & Calendar Export
- [ ] **Disable `"Already Joined"` button on iOS (`Rallies.swift` line 258):** Currently `.disabled(isSendingRequest)` does not include `|| isJoined`, allowing already-joined users to submit duplicate `rally_requests`.
- [ ] **Track & display `"Request Pending"` status** across `Rallies.swift`, `RalliesView.kt`, and `WebRalliesView` (query `rally_requests` for the current user so users can't spam duplicate join requests and see `"Pending Approval"` instead of `"Not Joined"`).
- [ ] **Add `"Add to Calendar"` button and live Attendee Count to `WebRalliesView` (`WebAppView.kt`):** Wire the existing `CalendarManager.addEventToCalendar(...)` and `rally_participants` count query; also reset `requestToast` whenever `selectedRally` changes.
- [ ] **Optimize Attendee Count query on Android/Compose (`RalliesView.kt`):** Use `Count.EXACT` with `head = true` (like `Rallies.swift`) instead of downloading all `rally_participants` rows just to call `.size`.
- [ ] **Add visual feedback for Calendar Export:**
  - On iOS (`CalendarManager.swift`), display a confirmation toast/alert when an event is saved or when calendar permission is denied (with a button to open iOS Settings).
  - On Android (`CalendarFunctions.android.kt`), parse `startDateIso` / `endDateIso` into epoch millis (`EXTRA_EVENT_BEGIN_TIME` / `EXTRA_EVENT_END_TIME`) and handle missing calendar apps gracefully.
  - On KMP iOS (`CalendarFunctions.ios.kt`), replace the unreliable `data:text/calendar` URI with native `EventKit` (`EKEventStore`) if `MainViewController` is ever used.

### 4.5 Real-Time Group Chat & Notifications
- [ ] **Wire `ActiveChatTracker` on iOS (`Chat.swift`) and Web/Desktop (`WebAppView.kt` -> `WebChatView`):**
  - In `Chat.swift` `MessageThreadView`, call `ActiveChatTracker.shared.setActiveGroup(groupId: viewModel.groupId.uuidString)` on appear / `groupId` change and `setActiveGroup(groupId: nil)` on disappear, plus `NotificationManager.shared.resetGroupMessageCount(groupId: ...)`.
  - In `WebChatView`, add `DisposableEffect(group.id)` to call `ActiveChatTracker.setActiveGroup(group.id)` and `NotificationManager.resetGroupMessageCount(group.id)`.
- [ ] **Fix `ChatViewModel` recreation bug in `Chat.swift`:**
  - Lines 33 and 119 instantiate `ChatViewModel(client: supabase, groupId: selectedRally.id)` inline in `body`. Move ownership to a `@StateObject` / cached ViewModel wrapper so SwiftUI re-renders don't recreate Realtime channels and re-decode `UserDefaults` repeatedly.
- [ ] **Unsubscribe Supabase Realtime channels on cleanup:**
  - In `ChatViewModel.kt` and `ChatViewModel.swift`, unsubscribe/remove `channel` and `readChannel` when the thread is disposed (`onCleared` / `deinit`), and filter `read_receipts` Realtime updates so they don't process events from unrelated groups.
- [ ] **Add pagination trigger for older messages on Android & Web/Desktop (`ChatView.kt`, `WebChatView`):**
  - `ChatViewModel.loadMessages(isRefresh = false)` is never called by UI scroll-to-top or a `"Load older messages"` button in `ChatView.kt` or `WebChatView`. Add automatic load-more at top of list (plus better affordance on iOS than pull-to-refresh).
- [ ] **Fix `Key.Enter` handling in `WebChatView` & `WebLoginForm` (`WebAppView.kt`):**
  - Filter `onKeyEvent` by `keyEvent.type == KeyEventType.KeyUp` (or `KeyDown` + consume) so pressing Enter does not trigger `sendMessage` / `login` twice.
- [ ] **Fix In-App Banner threshold & Web support:**
  - `NotificationManager.kt` sets `IN_APP_BANNER_THRESHOLD = 10`, meaning users inside the app never see any in-app notification for messages 1–9. Either make threshold `1` (with debounce/grouping) or clearly expose unread badges on the Chat tab and group list.
  - Render `SubtleInAppBannerOverlay` inside `WebContentView` (`WebAppView.kt`) by collecting `NotificationManager.inAppBannerState`.

### 4.6 Digital Waivers
- [ ] **Fix `"Wavers"` spelling typo** -> **`"Waivers"`** in `ContentView.swift` (lines 28, 53) and `App.kt` (line 153).
- [ ] **Add refresh support** to `WaversView.kt` (pull-to-refresh) and `WebWaiversView` (refresh button).
- [ ] **Enhance legal auditability of electronic signatures:** When inserting into `signed_waivers`, record timestamp (`signed_at`) and require an explicit checkbox/typed-name confirmation (`"I agree"`), if desired for liability enforceability.

### 4.7 ID Verification (`IDView` & `ImagePicker`)
- [ ] **Hide or adapt `"Take Photo"` on Desktop (`IDView.kt`, `ImagePicker.jvm.kt`):** On JVM Desktop (no camera), hide `"Take Photo"` or only show `"Select Image File"`.
- [ ] **Optimize Wasm image transfer (`ImagePicker.wasmJs.kt`):** Avoid converting `ByteArray` to a giant comma-separated decimal string (`Array.from(bytes).join(',')`) which spikes memory on multi-MB photos; pass Base64 or typed-array buffer directly.

### 4.8 Admin Console Parity (`Admin.swift` vs `AdminView.kt`)
- [ ] **Add Rally Logo Upload (file/photo picker + web URL fetch) and Date Pickers to `AdminView.kt` (`CreateRallyDialog` & `EditRallyDialog`):** Match `Admin.swift`, uploading `<RallyName>.png` to `RallyLogos` and validating `eventEnd >= eventStart`.
- [ ] **Add Delete Confirmation Dialog to `AdminView.kt` (`RalliesTabView`):** Currently tapping the trash icon deletes the rally and all its messages/participants/waivers **immediately with zero confirmation**.
- [ ] **Remove `.rotate(90f)` in `AdminView.kt` (`UserProfileDetailDialog` line 1666):** Render ID images upright just like `Admin.swift`, or add a manual rotate button.
- [ ] **Filter `"Removed"` accounts out of `RolesTabView` / `PermissionsTabView` and `eligibleUsers`:** Currently both `Admin.swift` and `AdminView.kt` include `"Removed"` profiles in Roles and Add-People lists.
- [ ] **Fix group lookup & cascade deletion bugs:**
  - In `ApprovalDetailSheet` (`Admin.swift`) and `ApprovalAdminDialog` (`AdminView.kt`), look up `groups` by `rally.id` (with `rally.name` fallback) rather than `name` alone.
  - In `deleteRally`, also delete `read_receipts` (for deleted messages) and delete the rally logo from `RallyLogos` storage bucket.
  - Rename `MockIDSheet` in `Admin.swift` to `SubmittedIDSheet` and pass the real admin `PersonInfo` rather than constructing a dummy one.

### 4.9 Settings, Themes & Caching Parity
- [ ] **Fix Web Settings discoverability (`WebAppView.kt`):** Expose Theme, Logout, and Delete Account clearly inside `WebSettingsView` (instead of relying solely on an unlabeled `DeleteForever` icon button right next to `Logout` in the sidebar).
- [ ] **Consistent theme application on iOS (`ContentView.swift`, `IDPromptView`, `Admin.swift`):** Replace hardcoded `.blue` accents with `person.themeColor` where appropriate.
- [ ] **Align `LocalDiskCache` across all targets:**
  - Add `CacheVersion.versionedKey(...)` to `LocalDiskCache.ios.kt` and `LocalDiskCache.wasmJs.kt` (currently missing, unlike `android`, `jvm`, `js`, and Swift `CacheManager.swift`).
  - Use `CachedRallyLogoImage` and `CachedProfileImage` in `WebAppView.kt` instead of raw uncached `AsyncImage(url = ...)`.
  - On Web (`LocalDiskCache.js.kt` & `LocalDiskCache.wasmJs.kt`), either persist image bytes in `IndexedDB` or stop writing timestamps to `localStorage` when bytes are only held in RAM.
- [ ] **Handle Rally Rename Logo Orphan Bug:** When `EditRally` renames a rally, either rename/re-upload `<newName>.png` in `RallyLogos` or have `getRallyImageURL` use `rally.eventImage` consistently.
- [ ] **Update `.github/workflows/docker-build.yml`:** Include `webApp/**` and `nginx.conf` in path triggers so Web-only fixes trigger container rebuilds automatically.

---

## 5. Pre-Submission Store Checklists

### 5.1 Apple App Store Connect Checklist
- [ ] Clean build in Release configuration with **no** `Test User` button, **no** `eggplantEmoji`, and **no** unused/beta Firebase frameworks.
- [ ] Verified opaque 1024×1024 App Icon (`hasAlpha: no`).
- [ ] `aps-environment` entitlement enabled + APNs Auth Key (`.p8`) configured in Firebase Console.
- [ ] `PrivacyInfo.xcprivacy` included in bundle and `ITSAppUsesNonExemptEncryption = NO` set in `Info.plist`.
- [ ] Accurate `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSCalendarsWriteOnlyAccessUsageDescription` strings.
- [ ] App Privacy Nutrition Label matches actual data collected (Email, Name, Phone, Photos/Sensitive Info [ID], User Content [Chat/Bio], Device ID [Push Token], Other Data sent to AI Summarization).
- [ ] Review Notes include:
  - Demo non-admin & admin credentials (`email` / `password`),
  - Clear explanation of why Government ID verification is required (physical automotive rally registration & liability verification),
  - Explanation of UGC moderation (Report / Block / Admin tools) and account deletion flow.

### 5.2 Google Play Console Checklist
- [ ] Signed Release `.aab` (`./gradlew :androidApp:bundleRelease`) built with `isMinifyEnabled = true`, `isShrinkResources = true`, ProGuard rules tested, and `mapping.txt` uploaded.
- [ ] `targetSdk = 36` verified on Android 15/16 devices/emulators (edge-to-edge insets, full-res `FileProvider` camera capture, background FCM notification delivery, calendar intent with start/end times).
- [ ] Store listing assets ready (512×512 icon, 1024×500 feature graphic, phone/tablet screenshots) with consistent app name (`NAS Rally`).
- [ ] Google Play Data Safety form completed accurately (including `User-IDs` encrypted in transit, optional/required flags, third-party AI processing, and both in-app + web-accessible account deletion URL).
- [ ] App Access instructions provided with demo credentials for Play reviewers.
- [ ] Expand automated tests beyond the current placeholder `1 + 2 == 3` tests in `SharedLogicAndroidHostTest.kt`, `SharedLogicIOSTest.kt`, `SharedLogicDesktopTest.kt`, and `SharedLogicWebTest.kt` to cover auth parsing, chat view models, waiver state, and deletion flows.
