# Debugging and Developer Information

This document provides deep technical documentation on NASRally Universal's architecture, data flows, platform implementations, build pipeline, testing setup, and known debugging gotchas for future developers.

---

## 1. Project Structure & Build Setup

### Gradle Modules & Targets

- **`:shared`** (`shared/build.gradle.kts`):
  - KMP targets: `android` (`com.android.kotlin.multiplatform.library`), `jvm()`, `js { browser() }`, `wasmJs { browser() }`, `iosArm64()`, `iosSimulatorArm64()`.
  - Produces static Apple framework `Shared` (`isStatic = true`) for Xcode integration.
  - Uses `BuildKonfig` (`packageName = "com.nasrally.nasrally.shared"`) to generate `BuildKonfig.SERVICE_KEY` at compile time.
  - Forces `kotlinx-datetime` to `0.8.0-0.6.x-compat` via `configurations.all { resolutionStrategy.eachDependency ... }` to prevent transitive version conflicts.
- **`:androidApp`** (`androidApp/build.gradle.kts`):
  - Application ID: `com.nasrally.nasrally`, `minSdk = 28`, `compileSdk = 36`, `targetSdk = 36`, Java 11 bytecode target.
  - Conditionally applies `com.google.gms.google-services` only when `androidApp/google-services.json` exists.
  - `release` build type currently has `isMinifyEnabled = false`.
- **`:desktopApp`** (`desktopApp/build.gradle.kts`):
  - Compose Desktop JVM app (`mainClass = "com.nasrally.nasrally.MainKt"`), native distribution formats: `Dmg`, `Msi`, `Deb` (`packageName = "com.nasrally.nasrally"`, `packageVersion = "1.0.0"`).
- **`:webApp`** (`webApp/build.gradle.kts`):
  - Targets `js { browser(); binaries.executable() }` and `wasmJs { browser(); binaries.executable() }`.
  - Hosts `webApp/src/webMain/resources/index.html` and `styles.css`.
- **`iosApp/`** (`iosApp/iosApp.xcodeproj/project.pbxproj`):
  - Native SwiftUI app (`PRODUCT_BUNDLE_IDENTIFIER = com.nasrally.nasrally`, `IPHONEOS_DEPLOYMENT_TARGET = 18.2`, `SWIFT_VERSION = 5.0`).
  - **Compile Kotlin Framework** build phase runs `./gradlew :shared:embedAndSignAppleFrameworkForXcode` (skipped when `OVERRIDE_KOTLIN_BUILD_IDE_SUPPORTED=YES`).
  - Reads `SERVICE_KEY` from `iosApp/Info.plist` (`$(SERVICE_KEY)`), backed by `iosApp/Configuration/Secrets.xcconfig`.

### Key Configuration & Deployment Files

| File | Purpose |
| :--- | :--- |
| `settings.gradle.kts` | Configures `google()`, `mavenCentral()`, `gradlePluginPortal()`, Foojay toolchain resolver (`1.0.0`), and includes `:androidApp`, `:desktopApp`, `:shared`, `:webApp`. |
| `gradle.properties` | Sets `kotlin.code.style=official`, `kotlin.daemon.jvmargs=-Xmx4096M`, `org.gradle.jvmargs=-Xmx6144M`, `org.gradle.configuration-cache=true`, `org.gradle.caching=true`, `android.nonTransitiveRClass=true`, `android.useAndroidX=true`. |
| `gradle/libs.versions.toml` | Central dependency & plugin version catalog. |
| `androidApp/src/main/AndroidManifest.xml` | Declares `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`; registers `MainActivity` and `AppFirebaseMessagingService` (`MESSAGING_EVENT`). |
| `androidApp/proguard-rules.pro` | Default ProGuard template (all rules currently commented out; `isMinifyEnabled = false`). |
| `Dockerfile` | Multi-stage build: `ubuntu:24.04` + OpenJDK 17 runs `./gradlew :webApp:wasmJsBrowserDistribution --no-daemon`, then copies `/app/webApp/build/dist/wasmJs/productionExecutable` into `nginx:alpine` exposing port `8089`. |
| `nginx.conf` | Serves `/usr/share/nginx/html` on port `8089` with SPA fallback (`/index.html`), gzip, security headers, strict CSP (`'wasm-unsafe-eval'`, Supabase HTTPS + WSS), 1-year immutable cache for hashed assets, 1-day cache for unhashed assets, and `no-store` for HTML. |
| `.github/workflows/docker-build.yml` | Builds and pushes `ghcr.io/pwtoothless/nas-rally-mp:latest` on `workflow_dispatch` or pushes affecting `shared/**` or `Dockerfile`. |
| `supabase_fcm_notifications.sql` | Creates `fcm_notifications_queue` (with RLS enabled for `service_role`), `notify_push()`, and `notify_new_message()` triggers calling the `push` Edge Function. |

---

## 2. Backend Schema, Storage & Edge Functions

Both KMP (`shared/.../SupabaseClient.kt`) and native iOS (`iosApp/iosApp/Background Stuff/Supabase.swift`) connect to `https://api-nas-rally.mayflower-paradise.us`.

### Database Tables & Foreign-Key Ordering

- **`profiles`**: `id` (UUID), `name`, `theme` (`"Auto"`, `"Blue"`, `"Red"`, etc.), `bio`, `privilege_level` (`"User"`, `"Admin"`, `"Removed"`), `tos` (Boolean), `insta_handle`, `car_model`, `phone_number`.
- **`groups`** & **`rallies`**:
  - **CRITICAL CREATION ORDER**: `groups` has a foreign-key relationship with `rallies` sharing the same UUID (`id = rallyId`). In both `AdminView.kt` (`CreateRallyDialog`) and `Admin.swift` (`CreateRallySheet`), the app **must insert into `groups` first** and `rallies` second.
  - **DELETION CASCADE ORDER** (`AdminView.kt` & `Admin.swift` `deleteRally`):
    1. Query `waivers` for `rally_id`, then delete matching rows from `signed_waivers` by `waiver_id`.
    2. Delete from `waivers` (`rally_id`), `messages` (`group_id`), `group_members` (`group_id`), `rally_requests` (`rally_id`), `rally_participants` (`rally_id`).
    3. Delete from `rallies` (`id`, with name fallback on iOS), then `groups` (`id`, with name fallback on iOS).
- **`rally_participants`**: `(rally_id, user_id)` — determines joined rallies in `loadPersonInfo` and waiver eligibility via inner join in `fetchUserWaivers`.
- **`rally_requests`**: `(id, user_id, rally_id)` — pending join requests created by `RalliesView` / `WebRalliesView` / `Rallies.swift` and processed in Admin `ApprovalsTabView`.
- **`group_members`**: `(group_id, user_id)` — determines visible chat rooms and push notification recipients in `notify_new_message()`.
- **`messages`**: `(id, group_id, sender_id, content, created_at)` — triggers `tr_notify_new_message` on `INSERT`.
- **`read_receipts`**: `(message_id, user_id, read_at)` — upserted when loading or receiving messages.
- **`waivers`** & **`signed_waivers`**: `waivers(id, rally_id, waiver_name, waiver_content)` and `signed_waivers(user_id, waiver_id)`.
- **`device_tokens`**: `(user_id, fcm_token, device_type)` — upserted with `onConflict = "user_id, fcm_token"`.
- **`notifications`** & **`fcm_notifications_queue`**: `tr_notify_new_message` inserts one row per group recipient (excluding sender) into **both** tables: `notifications` (`notification_type = 'out_of_app'`) and `fcm_notifications_queue` (`notification_type = 'in_app'`). Both tables fire `tr_push_*` -> `notify_push()` -> `net.http_post` to `/functions/v1/push` using `current_setting('app.push_service_token', true)`.
- **`sensitiveInfo`**: `(id, ccn, cvv, exp, name)` — helper models/functions exist (`Models.kt`, `SupabaseClient.kt` `@Suppress("UNUSED")`, `Objects.swift`), not currently wired into active UI flows.

### Storage Buckets & Path Conventions

| Bucket | Path Format | Access | Used By |
| :--- | :--- | :--- | :--- |
| `Profile Pictures` | `<UPPERCASE_USER_ID>/images/profile.jpg` | Public URL | `getProfileImageURL` |
| `RallyLogos` | `<RallyName>.png` | Public URL | `getRallyImageURL`, `CreateRallySheet`, `EditRallySheet` |
| `User-IDs` | `<UPPERCASE_USER_ID>/userid.png` | Authenticated download/upload | `fetchUserIDImageData`, `IDView.kt`, `Sensitive Info.swift` |

### RPC & Edge Functions

- **`rpc("delete_user_account", { target_user_id })`**: Called by `deleteUserAccount` in `SupabaseClient.kt` and `Supabase.swift` to delete auth credentials while preserving profile/waiver records for compliance.
- **`POST /functions/v1/ai-summarization`**: Authenticated with `Bearer <session.accessToken>`; returns `{ "summary": "...", "error": "..." }`.
- **`POST /functions/v1/push`**: Called server-side from Postgres `notify_push()` trigger.

---

## 3. Code Architecture & Component Details

### Shared Module (`shared/src/commonMain/kotlin/com/nasrally/nasrally/`)

#### Entry & Navigation (`App.kt`, `web/WebAppView.kt`, `theme/AppTheme.kt`)
- `App()` inspects `getPlatform().name`. If it contains `"Web"`, `"Java"`, `"JVM"`, `"Chrome"`, `"Firefox"`, `"Safari"`, `"Opera"`, or `"Edge"` (case-insensitive), it renders `WebApp()` instead of mobile `ContentView`.
- `ContentView` hosts a 5-tab (or 6-tab for `privligeLevel == "Admin"`) Material 3 `NavigationBar`: `Home` (0), `Rallies` (1), `Chat` (2), `Wavers` (3), `Settings` (4), `Admin` (5).
- `SubtleInAppBannerOverlay` renders at the top of `ContentView`, auto-dismisses after `delay(6000)`, and navigates to tab `2` (Chat) when tapped.
- `AppTheme` resolves `"blue"`, `"red"`, `"dark"`, `"light"`, or `"auto"` against `isSystemInDarkTheme()` (`BluePrimary = 0xFF1E54B3`, `RedPrimary = 0xFFC11326`).
- `WebApp()` provides a desktop/web layout (`WebAuthView` split card with `Key.Enter` login, `WebContentView` 280dp sidebar + 1280dp max-width workspace, Master-Detail `WebRalliesView`, Dual-Pane `WebChatView` with `Key.Enter` send, `WebWaiversView`, `WebSettingsView`, and shared `AdminView`).

#### Models & Auth (`Models.kt`, `SupabaseClient.kt`)
- `PersonInfo` & `SupabasePersonRow`: Maps DB `privilege_level` to Kotlin property `privligeLevel` (note the spelling in code).
- `PersonInfo.TEST_USER_ID = "54455354-5553-4552-0000-000000000001"` enables offline/local UI testing via the **Test User** button on login screens (`isTestUser` skips Supabase calls in `updateTheme`, `updateTOS`, `updateProfile`, `deleteUserAccount`, `HomeView`, `RalliesView`, `ChatView`, `WebHomeView`, `WebRalliesView`, `WebChatView`).
- `loadPersonInfo` queries `profiles`, then `rally_participants`, then `rallies` (`isIn`) to populate `ralliesJoined` and `rallieNames`. `loadPersonInfoOrCreateDefault` upserts a default `"User"` profile (`tos = false`) if missing.

#### Real-Time Chat (`ChatViewModel.kt`, `views/ChatView.kt`)
- **Pagination**: Loads 50 messages per page ordered by `created_at DESC` (`range(from, to)`).
- **Local Message Cache**: Immediately loads and saves top 50 messages in `LocalCache` under `"chat_messages_$groupId"`.
- **Realtime Channels**:
  - `supabase.channel("chat:$groupId")`: Listens for `PostgresAction.Insert` on `public.messages` filtered by `group_id = groupId`.
  - `supabase.channel("read_receipts:$groupId")`: Listens for `PostgresAction.Insert` on `public.read_receipts` (unfiltered; updates `_readReceipts` map by `messageId`).
- **Optimistic Send**: `sendMessage()` generates a `Uuid.random()`, prepends to `_messages`, inserts self read-receipt, and rolls back `_messages` if `supabase.from("messages").insert(...)` fails.
- **Active Thread Tracking**: `MessageThreadView` sets `ActiveChatTracker.setActiveGroup(viewModel.groupId)` inside `DisposableEffect` and clears it to `null` on dispose.

#### Notifications (`NotificationManager.kt`, `PushNotificationManager.kt`, `ActiveChatTracker.kt`)
- `PushNotificationManager` buffers `(pendingToken, pendingDeviceType)` if `supabase.auth.currentUserOrNull()` is `null` when FCM/APNs returns a token, and automatically registers on `supabase.auth.sessionStatus` emitting `SessionStatus.Authenticated`.
- `NotificationManager`:
  - `onInAppMessageReceived(...)`: Ignores messages matching `ActiveChatTracker.currentGroupId`. Increments per-group count and emits `InAppBannerData` once `IN_APP_BANNER_THRESHOLD` (`10`) is reached (then resets the counter to `0`). Notifies both `inAppBannerState` (`StateFlow` for Compose) and `onBannerDataChangedListener` (callback for Swift).
  - `shouldAllowOutOfAppNotification(groupId, cooldownMillis = 20_000L)`: Requires `>= cooldownMillis` since the group's last notification **and** `>= cooldownMillis / 2` (10s) since the global `_global_` timestamp.

#### Caching & Media (`CacheVersion.kt`, `LocalCache.kt`, `LocalDiskCache.kt`, `views/AsyncImage.kt`)
- `CacheVersion.CURRENT = "v1.0.0"` (`CacheManager.swift` has a matching `let cacheVersion = "v1.0.0"`).
- **Rally Logos** (`getCachedRallyLogoData`): Key `rally_logo_<sanitized_name>.png`, 7-day TTL (`7 * 24 * 60 * 60 * 1000L` ms). Validates decoded `ImageBitmap` before returning or caching; falls back to stale disk cache on network error. Also cached in `RallyLogoMemoryCache`.
- **Profile Photos** (`getCachedProfileImageBitmap`): Key `profile_<UPPER_USER_ID>.jpg`, cached in `ProfileImageMemoryCache` + `LocalDiskCache` (no TTL; call `invalidateCachedProfileImage` to bust).
- **ID Documents** (`getCachedUserIDImageData`): Key `id_<UPPER_USER_ID>.png`, only executes if `isAdmin == true`.
- **AI Summary** (`HomeView.kt`): Cached in `LocalCache` (`aiSummaryLastFetch_<id>`, `aiSummaryText_<id>`) with a **30-minute** (`1_800_000L` ms) manual refresh cooldown and **24-hour** (`86_400_000L` ms) auto-fetch expiration.

#### Calendar Export (`CalendarFunctions.kt`)
- `generateIcsContent(event)` builds an RFC 5545 `VCALENDAR` (`VEVENT`) string; `formatIcsDate` turns `YYYY-MM-DD` into `YYYYMMDDT090000Z` and appends `Z` to timestamps missing a trailing `Z`.

---

### Platform-Specific Implementations (`actual` & Native Apps)

| Feature | Android (`androidMain` & `androidApp`) | iOS (`iosMain` & `iosApp`) | Desktop (`jvmMain` & `desktopApp`) | Web (`jsMain`, `wasmJsMain`, `webApp`) |
| :--- | :--- | :--- | :--- | :--- |
| **Entry Point** | `MainActivity.kt` (`enableEdgeToEdge`, API 33+ `POST_NOTIFICATIONS`, FCM token) | `iOSApp.swift` (SwiftUI `App` + `AppDelegate` APNs/FCM + `Shared` singletons; `MainViewController.kt` Compose bridge also exists) | `desktopApp/.../main.kt` (`1280x800` Window -> `App()` -> `WebApp()`) | `webApp/.../main.kt` (`ComposeViewport` -> `WebApp()`) |
| **LocalCache** | `SharedPreferences("nasrally_cache")` via `ActivityThread` reflection (falls back to Java `Preferences`) | KMP: `NSUserDefaults.standardUserDefaults`; Swift: `UserDefaults.standard` | `java.util.prefs.Preferences.userRoot().node("nasrally_cache")` | `kotlinx.browser.localStorage` |
| **LocalDiskCache** | `app.cacheDir/nasrally_disk_cache` (uses `CacheVersion.versionedKey`, `.meta` files) | KMP: `NSCachesDirectory/nasrally_disk_cache`; Swift `CacheManager`: `CachesDirectory/nasrally_disk_cache` (uses `cacheVersion` + `.meta`) | `java.io.tmpdir/nasrally_disk_cache` (uses `CacheVersion.versionedKey`, `.meta` files) | In-memory `mutableMapOf` for bytes (lost on refresh); timestamps in `LocalCache` |
| **CalendarManager** | `Intent(Intent.ACTION_INSERT)` on `CalendarContract.Events.CONTENT_URI` via `ActivityThread` | KMP: `data:text/calendar` URL via `UIApplication`; Swift: `EKEventStore` (iOS 17+ write-only w/ full fallback) | Writes temp `.ics` file and calls `Desktop.getDesktop().open()` | Triggers `<a download>` Blob download (JS DOM directly; `@JsFun` on Wasm) |
| **ImagePicker** | `TakePicturePreview` / `PickVisualMedia` -> PNG `ByteArray` | KMP: `println` stub; Swift: `UIImagePickerController` in `Sensitive Info.swift` | AWT `FileDialog` + `ImageIO` -> PNG `ByteArray` | `<input type="file">` + `<canvas>` PNG conversion (`@JsFun` CSV byte string on Wasm) |
| **Platform Name** | `"Android ${Build.VERSION.SDK_INT}"` | `UIDevice` `systemName + systemVersion` | `"Java ${System.getProperty("java.version")}"` | JS: UA-parsed browser name; Wasm: `"Web with Kotlin/Wasm"` |

---

## 4. Known Quirks, Edge Cases & Debugging Tips

Keep these exact behaviors in mind when investigating bugs across platforms:

1. **Account Deletion Fallback Typo (`SupabaseClient.kt` & `Supabase.swift`)**:
   - `PersonInfo` / `SupabasePersonRow` map Kotlin/Swift `privligeLevel` to DB column `privilege_level`.
   - However, `deleteUserAccount` fallback updates `mapOf("privligeLevel" to "Removed")` (in `SupabaseClient.kt`) and `["privligeLevel": "Removed"]` (in `Supabase.swift`) when the `delete_user_account` RPC fails. If the RPC is missing or fails, the fallback update will fail unless the column name is `privilege_level`.
2. **`LocalDiskCache` CacheVersion & Web Persistence Inconsistencies**:
   - `LocalDiskCache.android.kt`, `LocalDiskCache.jvm.kt`, `LocalDiskCache.js.kt`, and Swift `CacheManager.swift` prefix keys with `CacheVersion.CURRENT` (`"v1.0.0"`), whereas `LocalDiskCache.ios.kt` and `LocalDiskCache.wasmJs.kt` use raw unprefixed keys.
   - On Web (`jsMain` and `wasmJsMain`), `LocalDiskCache` stores image bytes in an in-memory `mutableMapOf` while saving timestamps in `localStorage`. After a page reload, `getTimestamp` returns a recent timestamp while `getBytes` returns `null`, forcing a fresh fetch.
3. **AI Summary Auto-Refresh TTL Differs Between KMP and iOS**:
   - `HomeView.kt` (KMP) auto-refreshes every **24 hours** (`86_400_000L` ms).
   - `Home.swift` (iOS) auto-refreshes every **6 hours** (`21600` s).
   - Both enforce a **30-minute** manual pull-to-refresh cooldown (`1800` s). Note that `WebHomeView` (`WebAppView.kt`) currently does not display the AI Notification Summary section.
4. **Android Push Notification & Foreground State Handling**:
   - `AppFirebaseMessagingService.onMessageReceived` suppresses active-chat notifications via `ActiveChatTracker`, routes foreground messages to `NotificationManager.onInAppMessageReceived`, and rate-limits out-of-app alerts via `NotificationManager.shouldAllowOutOfAppNotification`. Note that after the out-of-app rate-limit check passes, `onMessageReceived` currently returns without constructing a local `NotificationCompat` notification (so data-only FCM messages won't display a system tray notification unless a `notification` payload is present or a builder is added).
   - `NotificationManager.isAppInForeground` defaults to `true` and is not automatically toggled in `MainActivity` / `App.kt` lifecycle callbacks.
   - `WebContentView` (`WebAppView.kt`) does not currently collect `NotificationManager.inAppBannerState` or render `SubtleInAppBannerOverlay`.
5. **Android Reflection Context Dependency**:
   - `CalendarFunctions.android.kt`, `LocalCache.android.kt`, and `LocalDiskCache.android.kt` obtain `Application` via `Class.forName("android.app.ActivityThread").getMethod("currentApplication")`. In JVM host unit tests or stripped environments where `ActivityThread` is unavailable, `LocalCache` falls back to `java.util.prefs.Preferences` and `LocalDiskCache` falls back to `java.io.tmpdir`.
6. **ID Image Orientation in Admin Dialog**:
   - `AdminView.kt` (`UserProfileDetailDialog`) applies `.rotate(90f)` when rendering the user's ID image, whereas `Admin.swift` (`UserProfileDetailSheet`) renders the image unrotated.
7. **Admin Rally Logo Upload Parity**:
   - `Admin.swift` (`CreateRallySheet` & `EditRallySheet`) uploads selected photos or fetched web images directly to the `RallyLogos` bucket as `<RallyName>.png`.
   - `AdminView.kt` (`CreateRallyDialog` & `EditRallyDialog`) only saves the `eventImage` text field (defaulting to `"$trimmedName.png"`) and does not upload image bytes to Supabase Storage.
8. **Web & Desktop Feature Parity Differences**:
   - `WebRalliesView` does not include the **Add to Calendar** button present in `RalliesView.kt` and `Rallies.swift`.
   - `WebAppView.kt` uses uncached `AsyncImage(url = ...)` in several places (`WebLoginForm`, `WebContentView` sidebar, `WebHomeView`, `WebRalliesView`, `WebChatView`) rather than `CachedRallyLogoImage` / `CachedProfileImage`.
   - `.github/workflows/docker-build.yml` triggers automatically on changes to `shared/**` and `Dockerfile`, so edits exclusively in `webApp/**` or `nginx.conf` require a manual `workflow_dispatch` (or updating the workflow `paths` filter).
9. **Test User Guards**:
   - `WaversView.kt` and `AdminView.kt` do not short-circuit on `person.isTestUser` before calling Supabase, unlike `HomeView`, `RalliesView`, and `ChatView`.
10. **Wasm/JS CSP & Nginx Caching**:
    - Both `webApp/src/webMain/resources/index.html` and `nginx.conf` enforce a `Content-Security-Policy` requiring `'wasm-unsafe-eval'` for Kotlin/Wasm execution and explicit `connect-src` permissions for `https://api-nas-rally.mayflower-paradise.us` and `wss://api-nas-rally.mayflower-paradise.us`. If the backend domain changes, update both `nginx.conf` and `index.html`.
11. **Xcode `InternalImportsByDefault` & `Secrets.xcconfig`**:
    - `Config.xcconfig` enables `-enable-upcoming-feature InternalImportsByDefault` in Debug, and `project.pbxproj` sets `DEVELOPMENT_TEAM = K8LZ9X4DR7` and references `Secrets.xcconfig`. Verify `SERVICE_KEY` is defined in `Secrets.xcconfig` if iOS Supabase requests fail with an empty API key.

---

## 5. Testing Setup & Artifacts

### Test Source Sets (`shared/`)

| Source Set | File | Coverage |
| :--- | :--- | :--- |
| `commonTest` | `shared/src/commonTest/kotlin/com/nasrally/nasrally/SharedCommonTest.kt` | Tests `generateIcsContent()` (`VCALENDAR` formatting) and `NotificationManager.shouldAllowOutOfAppNotification()` (first-allow + immediate throttle). |
| `androidHostTest` | `shared/src/androidHostTest/kotlin/com/nasrally/nasrally/SharedLogicAndroidHostTest.kt` | Placeholder test (`assertEquals(3, 1 + 2)`). `shared/build.gradle.kts` enables `withHostTest { isIncludeAndroidResources = true }`. |
| `iosTest` | `shared/src/iosTest/kotlin/com/nasrally/nasrally/SharedLogicIOSTest.kt` | Placeholder test (`assertEquals(3, 1 + 2)`). |
| `jvmTest` | `shared/src/jvmTest/kotlin/com/nasrally/nasrally/SharedLogicDesktopTest.kt` | Placeholder test (`assertEquals(3, 1 + 2)`). |
| `webTest` | `shared/src/webTest/kotlin/com/nasrally/nasrally/SharedLogicWebTest.kt` | Placeholder test (`assertEquals(3, 1 + 2)`). |

Device instrumentation tests for `:shared` are configured via `withDeviceTestBuilder` using `androidx.test.runner.AndroidJUnitRunner`.

### Running Tests & Inspecting Build Outputs

```bash
# Run shared multiplatform tests
./gradlew :shared:jvmTest :shared:testAndroidHostTest

# Run Web JS/Wasm tests (requires headless browser/Chromium environment)
./gradlew :shared:jsBrowserTest :shared:wasmJsBrowserTest

# Build artifacts locations
# - Android APK: androidApp/build/outputs/apk/
# - Web Wasm distribution: webApp/build/dist/wasmJs/productionExecutable/
# - iOS XCFramework/Framework: shared/build/xcode-frameworks/
```
