---
description: Root agent instructions and rule index for NASRally Universal (KMP Android/Desktop/Web + native SwiftUI iOS + Supabase).
---

# NASRally Universal — Agent Instructions (`AGENTS.md`)

You are working in **NASRally Universal**, a cross-platform automotive rally community and event-management app:
- **Android (`androidApp/` + `shared/src/androidMain`)** — Kotlin Multiplatform + Compose Multiplatform
- **Desktop (`desktopApp/` + `shared/src/jvmMain`)** — Compose Multiplatform (JVM)
- **Web (`webApp/` + `shared/src/jsMain`, `shared/src/wasmJsMain`)** — Compose Multiplatform (Kotlin/Wasm & Kotlin/JS)
- **iOS (`iosApp/`)** — **Pure native SwiftUI** (`supabase-swift`, `firebase-ios-sdk`). `:shared` is linked **only** for non-UI logic (`ActiveChatTracker`, `NotificationManager`, `PushNotificationManager`).
- **Backend (`supabase/`)** — PostgreSQL migrations, RLS policies, triggers, and Deno Edge Functions (TypeScript).

---

## Always-On Core Rules

1. **Read & Enforce Store Readiness & Parity**: Every change must respect [STORE_READINESS_AND_PARITY_AUDIT.md](./STORE_READINESS_AND_PARITY_AUDIT.md) — no regressions on UGC moderation, privacy disclosures, account deletion, RLS, or cross-platform feature parity.
2. **Pure SwiftUI on iOS**: Never build or route iOS screens through Kotlin/Compose Multiplatform (`ComposeUIViewController` / `MainViewController`). All iOS UI lives in `iosApp/` using SwiftUI.
3. **Store Compliance First**: Never ship changes that break Apple App Store or Google Play Store acceptance (no NSFW/profane code or easter eggs, no raw credit card/CVV models, no unused/beta Firebase SDKs, accurate permissions & privacy manifests, working logout/delete flows, edge-to-edge Android insets, full-res ID capture, background FCM delivery).
4. **No Unused or Dead Code**: Remove unused imports, variables, dead models, commented-out blocks, debug `print()`/`println()`, and unused dependencies as you encounter them. Do not leave scaffolding or unreferenced helpers behind.
5. **Android Runtime Performance**: Never use `ActivityThread` reflection, unbounded table fetches for counts, main-thread I/O or full-res bitmap decoding, unstable Compose state, or leaked Supabase Realtime channels.
6. **Follow Repo Syntax & Naming Conventions**: Match the exact syntax, formatting, and variable naming conventions for Kotlin, Gradle `.kts`, Swift, SQL, TypeScript, XML, and config files. Never introduce unprofessional or misspelled identifiers; respect canonical DB column names (`privilege_level`, not `privligeLevel`).
7. **Security & Verification**: Never commit secrets, keystores, or service-role keys. Always enforce authorization server-side via Supabase RLS / JWT checks. Verify builds and add real tests (not placeholders) for non-trivial changes.

---

## Detailed Rule Files (`.agent/rules/`)

Load and follow the applicable rule files before making changes:

| File | Scope |
| :--- | :--- |
| [01-store-readiness-and-parity.md](./.agent/rules/01-store-readiness-and-parity.md) | `STORE_READINESS_AND_PARITY_AUDIT.md` compliance, UGC moderation, legal/privacy, account deletion, cross-platform parity |
| [02-apple-app-store.md](./.agent/rules/02-apple-app-store.md) | Apple App Store submission rules (`iosApp/`, entitlements, privacy manifest, icons, SDK hygiene, review checklist) |
| [03-google-play-store.md](./.agent/rules/03-google-play-store.md) | Google Play Store submission rules (`androidApp/`, FCM, edge-to-edge, `FileProvider`, R8/signing, Data Safety) |
| [04-unused-code-hygiene.md](./.agent/rules/04-unused-code-hygiene.md) | Eliminating dead code, unused variables/imports/dependencies, stale mocks, and debug leftovers |
| [05-android-performance.md](./.agent/rules/05-android-performance.md) | Preventing Android runtime slowdowns, OOMs, recomposition churn, reflection, and Realtime/cache leaks |
| [06-ios-pure-swiftui.md](./.agent/rules/06-ios-pure-swiftui.md) | Pure SwiftUI mandate for iOS UI; strict boundary with Kotlin `:shared` |
| [07-coding-syntax-and-naming.md](./.agent/rules/07-coding-syntax-and-naming.md) | Language-by-language syntax rules and variable/type/file naming conventions |
| [08-security-testing-and-git.md](./.agent/rules/08-security-testing-and-git.md) | Secrets, RLS, error handling, testing, CI/CD (`Dockerfile`/`nginx.conf`), and verification workflow |

---

## Reference Docs

- [README.md](./README.md) — Architecture and feature overview
- [STORE_READINESS_AND_PARITY_AUDIT.md](./STORE_READINESS_AND_PARITY_AUDIT.md) — Full store readiness and parity checklist
- [Contributions.md](./Contributions.md) — File-by-file symbol catalog
- [debug_docs.md](./debug_docs.md) — Caching, Realtime, notification flows, and debugging notes
- [dependencies.md](./dependencies.md) — Gradle, KMP, and Swift Package Manager dependency inventory
