---
description: Strict mandate that all iOS UI must be built in pure SwiftUI (no Kotlin/Compose UI on iOS).
---

# iOS Pure SwiftUI Mandate (`iosApp/`)

## 1. Zero Kotlin / Compose UI on iOS
- **All iOS screens, navigation, dialogs, sheets, lists, controls, and visual layouts MUST be written in pure SwiftUI inside `iosApp/`.**
- **Do NOT** use Kotlin Multiplatform Compose UI (`ComposeUIViewController`, `MainViewController()`, `App()`) to render any iOS screen, modal, or embedded component.
- Do **not** add new Compose UI screens intended for iOS. Keep any Compose UI work strictly targeted at Android (`androidApp/`), Desktop (`desktopApp/`), and Web (`webApp/`).
- If `shared/src/iosMain/kotlin/com/nasrally/nasrally/MainViewController.kt` is encountered, do **not** wire it into `iosApp/`; treat it as legacy/unused bridging unless explicitly asked to remove or maintain it.

## 2. Allowed Boundary with `:shared` (Non-UI Only)
The iOS app links `:shared` (`Shared.framework`) **only** for lightweight non-UI cross-platform state/helpers:
- `ActiveChatTracker`
- `NotificationManager`
- `PushNotificationManager`

Do **not** expand `:shared` into iOS view rendering, navigation stacks, SwiftUI-to-Compose wrappers, or duplicating Supabase Auth/UI flows already handled natively via `supabase-swift` in `iosApp/iosApp/Background Stuff/Supabase.swift`.

## 3. Native SwiftUI Best Practices for `iosApp/`
- **Use UIKit/AppKit only when SwiftUI lacks native capability** (e.g., `UIImagePickerController` for camera capture, `EKEventStore` for EventKit calendar writes). Wrap minimally with `UIViewControllerRepresentable`.
- **Own ViewModels properly**: Never instantiate `ObservableObject` ViewModels (like `ChatViewModel`) inline inside a view's `body` — store them in `@StateObject` (owner) or `@ObservedObject` (injected) so SwiftUI re-renders do not recreate Realtime channels or re-decode `UserDefaults`.
- **Use `@MainActor`** for UI state updates and root auth transitions (`personInfo = nil` on logout/deletion).
- **Use modern SwiftUI navigation**: Use a single `NavigationStack` consistently for all roles (including `Admin`).
- **Apply `person.themeColor` consistently** instead of hardcoding `.blue` accents.
- **Cancel/unsubscribe async tasks & Realtime channels** in `.task`, `onDisappear`, or `deinit` and wire `ActiveChatTracker.shared.setActiveGroup(...)` cleanly on chat appear/disappear/group change.
