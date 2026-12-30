---
description: Apple App Store submission, review compliance, privacy manifest, entitlements, and iOS release hygiene rules.
---

# Apple App Store Submission Rules (`iosApp/`)

Follow these rules for any change touching `iosApp/`, `project.pbxproj`, `Info.plist`, `Config.xcconfig`, entitlements, assets, or Swift Package dependencies.

## 1. Content, Professionalism & Review Safety
- **Zero NSFW / profane code or easter eggs**: Never introduce profane variable names, inappropriate emojis, jokes, or hidden conditional UI (e.g., the removed `penisChance`/`eggplantEmoji` in `Admin.swift`). Remember that Apple reviewers inspect UI, strings, and sometimes assets/metadata.
- Keep user-facing names accurate and non-misleading (do not leave names like `MockIDSheet` for production views).

## 2. Session, Logout & Account Deletion Flow
- Both **Logout** and **Delete Account** must:
  1. Await the Supabase operation (`signOut()` / `deleteUserAccount`),
  2. Clear local caches (`UserDefaults`, `CacheManager`, `MemoryImageCache`), and
  3. Reset the root auth state (`personInfo = nil`) on `@MainActor` so the user reliably transitions back to `LoginView`.
- Never trap a signed-out or deleted user inside `ContentView`.

## 3. App Icon & Assets
- The `1024×1024` iOS App Store icon (`AppIcon.appiconset`) **must be opaque RGB with no alpha channel (`hasAlpha: no`)**.
- Ensure `Contents.json` variants (default, dark, tinted) are intentional and valid — no accidental duplicates or transparent cutouts.

## 4. Entitlements, Signing & Configuration
- Maintain `iosApp/iosApp/iosApp.entitlements` with `aps-environment` and keep `CODE_SIGN_ENTITLEMENTS` configured for both Debug and Release in `project.pbxproj`.
- Keep `Config.xcconfig`, `project.pbxproj`, and `GoogleService-Info.plist` aligned on:
  - `PRODUCT_BUNDLE_IDENTIFIER = com.nasrally.nasrally`
  - `DEVELOPMENT_TEAM = K8LZ9X4DR7`
- Keep `<key>ITSAppUsesNonExemptEncryption</key><false/>` in `Info.plist` (unless non-exempt encryption is actually added).
- Increment `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` cleanly for App Store Connect uploads.

## 5. Permissions & Purpose Strings
- Every permission prompt string must be **specific, accurate, and user-benefiting**:
  - `NSCameraUsageDescription`: explain capturing driver's license / government-issued ID for rally verification (not vague phrases like `"Take and Send Pictures"`).
  - `NSPhotoLibraryUsageDescription`: explain selecting a profile photo or uploading an ID document.
  - `NSCalendarsWriteOnlyAccessUsageDescription`: keep **write-only** calendar access (`requestWriteOnlyAccessToEvents`); do **not** add a `requestFullAccessToEvents` fallback unless reading events is genuinely required.
- Always surface user-friendly confirmation or error feedback (with a Settings link when denied) for calendar export and media permissions.

## 6. Privacy Manifest (`PrivacyInfo.xcprivacy`)
- Keep `iosApp/iosApp/PrivacyInfo.xcprivacy` included in the `iosApp` target and updated whenever new Required Reason APIs or collected data types are added.
- Declared APIs must include:
  - `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`)
  - `NSPrivacyAccessedAPICategoryFileTimestamp` (`C617.1` / `DDA9.1`)
- Keep `NSPrivacyCollectedDataTypes` strictly aligned with the App Store Connect Privacy Nutrition Label and `privacy-policy.md`.

## 7. SDK & Binary Hygiene
- Link **only** Firebase SPM products actually imported in Swift (`FirebaseCore`, `FirebaseMessaging`).
- **Never** link `*-Beta` SDKs (`FirebaseAppDistribution-Beta`, `FirebaseInAppMessaging-Beta`), `FirebaseAnalytics`, or unused Firebase products in `iosApp` — they cause bloat, extra privacy disclosures, and rejection risk.

## 8. Navigation & Device Family Support
- Wrap every `SettingsView` / profile / admin path in a single consistent `NavigationStack` (never create an `if/else` branch that strips `NavigationStack` for Admin users).
- Respect `TARGETED_DEVICE_FAMILY` and supported orientations: if iPad (`"1,2"`) is enabled, support all 4 orientations (or set `UIRequiresFullScreen = YES` intentionally) and verify layouts on iPad Simulator; otherwise target iPhone-only (`"1"`).

## 9. Pre-Submission Review Readiness
Before recommending submission, verify:
- Release build compiles cleanly with no unused/beta SDKs.
- Review Notes include demo non-admin & admin credentials, rationale for government ID verification, and instructions for UGC report/block and account deletion.
