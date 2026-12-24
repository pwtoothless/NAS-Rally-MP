# NASRally Universal

NASRally is a cross-platform automotive rally community and event-management application. It is built with **Kotlin Multiplatform (KMP)** and **Compose Multiplatform** for Android, Desktop (JVM), and Web (Kotlin/Wasm & Kotlin/JS), paired with a native **SwiftUI** iOS application that integrates with the shared Kotlin module for notification and chat-tracking state.

---

## Key Features

- **Authentication & Onboarding**: Email/password sign-in and sign-up backed by Supabase Auth, a local offline **Test User** preview mode, mandatory Terms of Service acceptance, profile setup (name, phone, Instagram handle, car model, bio), and optional government ID upload.
- **Home Dashboard & AI Notification Summary**: Personalized welcome card and an AI-generated summary of recent notifications powered by the Supabase `ai-summarization` Edge Function with client-side caching and rate-limited refresh.
- **Rallies Directory & Calendar Export**: Browse rally events, view event dates, cost, descriptions, and live attendee counts, submit join requests for admin approval, and export events to the native device calendar (Android `CalendarContract`, iOS `EventKit` / `.ics`, Desktop `.ics` launch, Web `.ics` download).
- **Real-Time Group Chat**: Event-scoped group channels powered by Supabase Realtime (`messages` and `read_receipts`), paginated history (50 messages per page), local message caching, read-receipt inspection (`readCount/totalMembers`), and sender profile quick-sheets.
- **Digital Waivers**: Separate **Pending** and **Signed** tabs for event waivers, full agreement viewer, and one-tap electronic signing persisted to `signed_waivers`.
- **Profile, Themes & Account Management**: Inline profile editing, government ID photo capture/upload (`User-IDs` storage bucket), dynamic theme switching (`Auto`, `Blue`, `Red` across light/dark system modes), logout, and two-step account deletion.
- **Admin Console**: Available to users with `privilege_level == "Admin"`:
  - **Users**: View active users, inspect profiles and uploaded ID documents, and delete accounts.
  - **Rallies**: Create rallies (automatically creating the linked chat group, optional waiver, and enrolling the admin), edit rally details, manage attendees, and check per-attendee waiver completion.
  - **Roles**: Promote/demote users between `User` and `Admin`.
  - **Approvals**: Approve or decline pending `rally_requests` (individually or via *Approve All*), automatically adding approved users to `rally_participants` and `group_members`.
- **Push & In-App Notifications**: Firebase Cloud Messaging (FCM) on Android and APNs + FCM on iOS, driven by PostgreSQL triggers (`supabase_fcm_notifications.sql`), with active-thread suppression (`ActiveChatTracker`), in-app banner accumulation (`NotificationManager`), and out-of-app rate limiting.

---

## Architecture & Project Structure

NASRally uses a single Gradle multi-module build alongside an Xcode project for iOS:

```text
NASRally-Universal/
├── shared/          # KMP core: models, Supabase client, ViewModels, Compose UI, expect/actuals
├── androidApp/      # Android entry point (MainActivity, AppFirebaseMessagingService)
├── desktopApp/      # JVM Compose Desktop launcher (1280x800 window)
├── webApp/          # Kotlin/Wasm & Kotlin/JS web launcher (ComposeViewport)
├── iosApp/          # Native SwiftUI iOS app + Xcode project consuming :shared framework
├── gradle/          # Gradle wrapper and libs.versions.toml version catalog
├── Dockerfile       # Multi-stage Wasm/JS build + Nginx static container
├── nginx.conf       # Nginx CSP, caching, gzip, and SPA routing on port 8089
└── supabase_fcm_notifications.sql  # Postgres tables & triggers for FCM/in-app push
```

### Platform UI Routing

- **Android (`:androidApp`)**: Renders `App()` from `:shared` with a Material 3 bottom `NavigationBar` (`Home`, `Rallies`, `Chat`, `Wavers`, `Settings`, and conditional `Admin`) plus the floating `SubtleInAppBannerOverlay`.
- **Desktop (`:desktopApp`) & Web (`:webApp`)**: `App()` detects desktop/web platforms via `getPlatform().name` and routes to `WebApp()` (`shared/.../web/WebAppView.kt`), while `:webApp` invokes `WebApp()` directly. `WebApp()` renders a multi-pane workspace with a persistent navigation sidebar and master-detail layouts for Rallies and Chat.
- **iOS (`iosApp/`)**: Uses native SwiftUI (`iOSApp.swift`, `ContentView.swift`, `Menus/*.swift`) with `supabase-swift` and `firebase-ios-sdk`, while linking the `:shared` static framework (`Shared.framework`) to share `ActiveChatTracker`, `NotificationManager`, and `PushNotificationManager`. A `ComposeUIViewController` bridge (`MainViewController.kt`) also exists in `shared/iosMain`.

For a complete file-by-file symbol catalog, see [Contributions.md](Contributions.md). For implementation specifics and troubleshooting notes, see [debug_docs.md](debug_docs.md). For library versions and SDK configuration, see [dependencies.md](dependencies.md).

### Current Progress
[![PathToShip Certified: 91/100](https://pathtoship.com/api/badge/certified/ecf6b7a1-a544-4e26-a67e-1c4fff14ecb4?variant=seal)](https://pathtoship.com/certified/ecf6b7a1-a544-4e26-a67e-1c4fff14ecb4)

---

## Backend Overview (Supabase)

The app connects to `https://api-nas-rally.mayflower-paradise.us` using Auth, Postgrest, Realtime, Storage, and Edge Functions:

| Layer | Identifiers |
| :--- | :--- |
| **Database Tables** | `profiles`, `rallies`, `rally_participants`, `rally_requests`, `groups`, `group_members`, `messages`, `read_receipts`, `waivers`, `signed_waivers`, `device_tokens`, `notifications`, `fcm_notifications_queue`, `sensitiveInfo` |
| **Storage Buckets** | `Profile Pictures` (`<USER_ID>/images/profile.jpg`), `RallyLogos` (`<RallyName>.png`), `User-IDs` (`<USER_ID>/userid.png`) |
| **Edge Functions & RPC** | `/functions/v1/ai-summarization`, `/functions/v1/push`, RPC `delete_user_account(target_user_id)` |

---

## Setup & Running

### Prerequisites

- **JDK 21 / JDK 17+** (Gradle daemon JVM toolchain is configured for Azul JDK 21 in `gradle/gradle-daemon-jvm.properties`; `Dockerfile` builds with OpenJDK 17)
- **Android Studio / Android SDK** (Compile/Target SDK 36, Min SDK 28)
- **Xcode 16+** (iOS Deployment Target 18.2, Swift 5) for iOS builds
- **Docker** (optional, for containerized web builds)

### Configuration Files

- **Android Firebase**: Place `androidApp/google-services.json` to enable the `com.google.gms.google-services` plugin (applied conditionally in `androidApp/build.gradle.kts`).
- **iOS Secrets & Firebase**: Provide `iosApp/Configuration/Secrets.xcconfig` defining `SERVICE_KEY` (read from `Info.plist`) and `iosApp/iosApp/GoogleService-Info.plist` for Firebase.
- **Shared Supabase Publishable Key**: Configured via `buildkonfig` in `shared/build.gradle.kts` (`BuildKonfig.SERVICE_KEY`).
- **Database Triggers**: Run `supabase_fcm_notifications.sql` in Supabase SQL Editor and set the `app.push_service_token` custom GUC to your `service_role` JWT.

### Build & Run Commands

```bash
# Android debug APK
./gradlew :androidApp:assembleDebug

# Desktop JVM application
./gradlew :desktopApp:run

# Web (Wasm/JS) dev server or production bundle
./gradlew :webApp:wasmJsBrowserDevelopmentRun
./gradlew :webApp:wasmJsBrowserDistribution

# Web (JS) dev server
./gradlew :webApp:jsBrowserDevelopmentRun

# Run unit tests (shared common, JVM desktop, Android host, Web)
./gradlew :shared:jvmTest :shared:testAndroidHostTest :shared:jsBrowserTest

# Build and run the Web container locally (serves on port 8089)
docker build -t nasrally-web .
docker run -p 8089:8089 nasrally-web
```

For **iOS**, open `iosApp/iosApp.xcodeproj` in Xcode and build/run the `iosApp` scheme (which invokes `./gradlew :shared:embedAndSignAppleFrameworkForXcode` automatically during the build phase).

---

## Related Documentation

- [debug_docs.md](debug_docs.md) — Detailed code walkthroughs, caching/realtime/notification flows, known quirks, and debugging guidance.
- [dependencies.md](dependencies.md) — Full inventory of Gradle plugins, KMP/platform libraries, Swift Package Manager dependencies, and build/container tooling.
- [Contributions.md](Contributions.md) — Exhaustive catalog of files, classes, functions, and composables.
