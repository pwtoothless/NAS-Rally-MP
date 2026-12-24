# Project Dependencies

This document lists all Gradle plugins, Kotlin Multiplatform libraries, Android/Desktop/Web dependencies, native iOS Swift Package Manager packages, and build/container tooling configured in the NASRally Universal repository.

---

## Tooling & SDK Baselines

| Tool / SDK | Version / Value | Configured In |
| :--- | :--- | :--- |
| **Gradle Wrapper** | `9.9.1` (`gradle-9.9.1-bin.zip`) | `gradle/wrapper/gradle-wrapper.properties` |
| **Gradle Daemon JVM** | Azul JDK `21` | `gradle/gradle-daemon-jvm.properties` |
| **Foojay Toolchain Resolver** | `1.0.0` | `settings.gradle.kts` |
| **Kotlin** | `2.4.10` | `gradle/libs.versions.toml` |
| **Android Gradle Plugin (AGP)** | `9.4.1` | `gradle/libs.versions.toml` |
| **Android SDKs** | `compileSdk = 36`, `targetSdk = 36`, `minSdk = 28`, JVM Target `11` | `gradle/libs.versions.toml`, `shared/build.gradle.kts`, `androidApp/build.gradle.kts` |
| **Compose Multiplatform** | `1.11.1` (Material 3 `1.11.0-alpha07`) | `gradle/libs.versions.toml` |
| **iOS Deployment Target** | `18.2` (`arm64`, `iphonesimulator` + `iphoneos`, Swift `5.0`) | `iosApp/iosApp.xcodeproj/project.pbxproj` |
| **Docker Builder / Runtime** | `ubuntu:24.04` (OpenJDK 17) -> `nginx:alpine` (port `8089`) | `Dockerfile`, `nginx.conf` |

---

## Gradle Plugins (`gradle/libs.versions.toml`)

| Alias | Plugin ID | Version | Applied In |
| :--- | :--- | :--- | :--- |
| `androidApplication` | `com.android.application` | `9.4.1` | `:androidApp` |
| `androidMultiplatformLibrary` | `com.android.kotlin.multiplatform.library` | `9.4.1` | `:shared` |
| `composeMultiplatform` | `org.jetbrains.compose` | `1.11.1` | `:shared`, `:desktopApp`, `:webApp` |
| `composeCompiler` | `org.jetbrains.kotlin.plugin.compose` | `2.4.10` | `:shared`, `:androidApp`, `:desktopApp`, `:webApp` |
| `kotlinJvm` | `org.jetbrains.kotlin.jvm` | `2.4.10` | `:desktopApp` |
| `kotlinMultiplatform` | `org.jetbrains.kotlin.multiplatform` | `2.4.10` | `:shared`, `:webApp` |
| `kotlinSerialization` | `org.jetbrains.kotlin.plugin.serialization` | `2.4.10` | `:shared` |
| `google-services` | `com.google.gms.google-services` | `4.4.2` | `:androidApp` (conditionally when `androidApp/google-services.json` exists) |
| `buildkonfig` | `com.codingfeline.buildkonfig` | `0.23.0` | `:shared` |

---

## Shared Module Dependencies (`:shared`)

### `commonMain`

| Library | Coordinates | Version | Purpose |
| :--- | :--- | :--- | :--- |
| **Supabase BOM** | `io.github.jan-tennert.supabase:bom` | `3.0.3` | Aligns Supabase Kotlin client modules |
| **Supabase Postgrest** | `io.github.jan-tennert.supabase:postgrest-kt` | `3.0.3` (BOM) | Database queries, inserts, upserts, deletes, RPCs |
| **Supabase Auth** | `io.github.jan-tennert.supabase:auth-kt` | `3.0.3` (BOM) | Email/password auth and session management |
| **Supabase Realtime** | `io.github.jan-tennert.supabase:realtime-kt` | `3.0.3` (BOM) | Postgres insert streams for `messages` & `read_receipts` |
| **Supabase Storage** | `io.github.jan-tennert.supabase:storage-kt` | `3.0.3` (BOM) | Profile photos, rally logos, and authenticated ID docs |
| **Kotlinx Serialization JSON** | `org.jetbrains.kotlinx:kotlinx-serialization-json` | `1.7.3` | DTO serialization, local message caching, Edge Function JSON |
| **Kotlinx DateTime** | `org.jetbrains.kotlinx:kotlinx-datetime` | `0.8.0-0.6.x-compat` | Timestamps & cache expiration (forced via `resolutionStrategy`) |
| **Compose Runtime / Foundation / UI** | `org.jetbrains.compose.*` | `1.11.1` | Core Compose Multiplatform UI framework |
| **Compose Material 3** | `org.jetbrains.compose.material3:material3` | `1.11.0-alpha07` | Material 3 components & dynamic color schemes |
| **Compose Material Icons Extended** | `compose.materialIconsExtended` | `1.11.1` | UI vector icons (declared with `@Suppress("DEPRECATION")`) |
| **Compose Components Resources** | `org.jetbrains.compose.components:components-resources` | `1.11.1` | Multiplatform resources & `decodeToImageBitmap()` |
| **Compose UI Tooling Preview** | `org.jetbrains.compose.ui:ui-tooling-preview` | `1.11.1` | Composable `@Preview` annotations |
| **Lifecycle ViewModel / Runtime Compose** | `org.jetbrains.androidx.lifecycle:lifecycle-viewmodel-compose`, `lifecycle-runtime-compose` | `2.11.0-beta01` | Compose lifecycle integration |

### `commonTest`

- `org.jetbrains.kotlin:kotlin-test` (`2.4.10`)

### Platform Source Sets in `:shared`

| Source Set | Dependency | Version | Purpose |
| :--- | :--- | :--- | :--- |
| **`androidMain`** | `androidx.activity:activity-compose` | `1.13.0` | Activity Result launchers for `ImagePicker.android.kt` |
| **`androidMain`** | `org.jetbrains.compose.ui:ui-tooling`, `ui-tooling-preview` | `1.11.1` | Compose tooling & previews |
| **`androidMain`** | `io.ktor:ktor-client-cio` | `3.0.3` | Ktor HTTP engine for Supabase & image/Edge Function calls |
| **`androidMain`** | `com.google.firebase:firebase-bom` / `firebase-messaging` | `33.7.0` | Android Firebase Cloud Messaging support |
| **`androidRuntimeClasspath`** | `org.jetbrains.compose.ui:ui-tooling` | `1.11.1` | Runtime Compose preview inspection |
| **`jvmMain`** | `io.ktor:ktor-client-cio` | `3.0.3` | Ktor HTTP engine for Desktop JVM |
| **`jsMain`** | `org.jetbrains.kotlin-wrappers:kotlin-browser` | `2026.8.4` | Typed browser DOM/navigator APIs (`Platform.js.kt`) |
| **`jsMain`** | `io.ktor:ktor-client-js` | `3.0.3` | Ktor HTTP engine for Kotlin/JS |
| **`iosMain`** | `io.ktor:ktor-client-darwin` | `3.0.3` | Ktor Darwin HTTP engine for iOS framework |

*(Note: `wasmJsMain` relies on transitive Ktor/browser dependencies pulled in by the Compose & Supabase KMP artifacts and uses `@JsFun` interop for DOM file picking and `.ics` download.)*

---

## Android App Dependencies (`:androidApp`)

| Dependency | Version | Purpose |
| :--- | :--- | :--- |
| `project(":shared")` | Local | Shared KMP logic, Supabase client, Compose UI |
| `com.google.firebase:firebase-bom` | `33.7.0` | Aligns Firebase Android SDK versions |
| `com.google.firebase:firebase-messaging` | `33.7.0` (BOM) | FCM token retrieval (`MainActivity`) & push service (`AppFirebaseMessagingService`) |
| `androidx.activity:activity-compose` | `1.13.0` | `ComponentActivity.setContent`, `enableEdgeToEdge()`, permission launcher |
| `org.jetbrains.compose.ui:ui-tooling-preview` | `1.11.1` | `@Preview` support |
| `org.jetbrains.compose.ui:ui-tooling` (`debugImplementation`) | `1.11.1` | Debug Compose layout inspector & preview rendering |

---

## Desktop App Dependencies (`:desktopApp`)

| Dependency | Version | Purpose |
| :--- | :--- | :--- |
| `project(":shared")` | Local | Shared KMP logic and `App()` -> `WebApp()` UI |
| `compose.desktop.currentOs` | `1.11.1` | Skiko/Compose Desktop native windowing for host OS |
| `org.jetbrains.kotlinx:kotlinx-coroutines-swing` | `1.11.0` | Swing/AWT main dispatcher for Compose Desktop |
| `org.jetbrains.compose.ui:ui-tooling-preview` | `1.11.1` | Preview annotations |

---

## Web App Dependencies (`:webApp`)

| Dependency | Version | Purpose |
| :--- | :--- | :--- |
| `project(":shared")` | Local | Shared KMP logic and `WebApp()` UI |
| `org.jetbrains.compose.ui:ui` | `1.11.1` | `ComposeViewport` browser canvas mounting |

---

## iOS App Dependencies (`iosApp/`)

The native SwiftUI iOS target consumes the compiled Kotlin `:shared` static framework (`Shared`) plus two Swift Package Manager (SPM) repositories pinned in `iosApp/iosApp.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.

### Local Framework

- **`Shared.framework`** (`:shared` Kotlin/Native static framework built via `./gradlew :shared:embedAndSignAppleFrameworkForXcode`): Used in Swift for `ActiveChatTracker.shared`, `NotificationManager.shared`, and `PushNotificationManager.shared`.

### Swift Package Manager (`Package.resolved` & `project.pbxproj`)

| Package | Repository | Resolved Version | Linked Products in `project.pbxproj` |
| :--- | :--- | :--- | :--- |
| **`supabase-swift`** | `https://github.com/supabase/supabase-swift.git` | `2.55.1` (min `2.22.0`) | `Supabase`, `Auth`, `PostgREST`, `Realtime`, `Storage`, `Functions` |
| **`firebase-ios-sdk`** | `https://github.com/firebase/firebase-ios-sdk` | `12.19.2` (min `12.19.2`) | `FirebaseCore`, `FirebaseMessaging`, `FirebaseAnalytics`, `FirebaseAnalyticsCore`, `FirebaseAnalyticsIdentitySupport`, `FirebaseAppCheck`, `FirebaseAppDistribution-Beta`, `FirebaseAuth`, `FirebaseAuthCombine-Community`, `FirebaseDatabase`, `FirebaseFirestore`, `FirebaseFirestoreCombine-Community`, `FirebaseFunctions`, `FirebaseFunctionsCombine-Community`, `FirebaseInAppMessaging-Beta`, `FirebasePerformance`, `FirebaseRemoteConfig`, `FirebaseStorage`, `FirebaseStorageCombine-Community` |

*Transitive SPM packages pinned in `Package.resolved`*: `swift-crypto` (`4.5.2`), `swift-http-types` (`1.7.0`), `swift-asn1` (`1.7.2`), `swift-clocks` (`1.1.1`), `swift-concurrency-extras` (`1.4.1`), `swift-issue-reporting` (`2.1.0`), `xctest-dynamic-overlay` (`1.13.1`), `app-check` (`11.3.2`), `GoogleUtilities` (`8.1.3`), `GoogleAppMeasurement` (`12.19.2`), `GoogleDataTransport` (`10.1.1`), `google-ads-on-device-conversion-ios-sdk` (`3.7.0`), `gtm-session-fetcher` (`5.3.1`), `interop-ios-for-google-sdks` (`101.0.0`), `promises` (`2.4.1`), `grpc-binary` (`1.69.1`), `abseil-cpp-binary` (`1.2024072200.0`), `leveldb` (`1.22.5`), `nanopb` (`2.30910.1`).

### Apple System Frameworks Used in Swift Source

- `SwiftUI`, `UIKit`, `Foundation`, `Combine`, `PhotosUI`, `EventKit`, `UserNotifications`

---

## Declared / Unused Catalog Entries (`gradle/libs.versions.toml`)

The following entries are defined in `gradle/libs.versions.toml` but are not currently referenced by any module's `build.gradle.kts` (kept for potential future use or testing expansion):

- `dev.gitlive:firebase-messaging` (`2.1.0`)
- `androidx.core:core-ktx` (`1.19.0`)
- `androidx.appcompat:appcompat` (`1.8.0`)
- `junit:junit` (`4.13.2`), `org.jetbrains.kotlin:kotlin-test-junit` (`2.4.10`), `androidx.test.ext:junit` (`1.3.0`), `androidx.test.espresso:espresso-core` (`3.7.0`)
