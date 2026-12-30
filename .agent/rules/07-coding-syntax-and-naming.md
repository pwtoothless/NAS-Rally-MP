---
description: Proper coding syntax, formatting, and variable/type/file naming conventions for every language in NASRally Universal.
---

# Coding Syntax & Naming Conventions (All Repo Languages)

## 1. Quick Reference: Naming Conventions

| Language / Format | Files | Types / Classes | Functions / Methods | Variables / Properties | Constants |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Kotlin (`.kt`)** | `PascalCase.kt` | `PascalCase` | `camelCase` (`@Composable`: `PascalCase`) | `camelCase` (no Hungarian prefixes) | `UPPER_SNAKE_CASE` (`const val`) |
| **Gradle KTS (`.kts`)** | `build.gradle.kts` | — | `camelCase` | `camelCase` | `UPPER_SNAKE_CASE` |
| **Swift (`.swift`)** | `PascalCase.swift` | `PascalCase` | `camelCase` | `camelCase` (`is`/`has`/`should` booleans) | `camelCase` (Swift convention) |
| **SQL (`.sql`)** | `NNN_snake_case.sql` | `snake_case` tables/views | `snake_case` | `snake_case` columns/params | `UPPERCASE` SQL keywords |
| **TypeScript (`.ts`)** | `kebab-case.ts` / `index.ts` | `PascalCase` | `camelCase` | `camelCase` | `UPPER_SNAKE_CASE` |
| **XML (`.xml`)** | `snake_case.xml` | — | — | `snake_case` IDs/strings (`@string/app_name`) | — |
| **HTML/CSS** | `kebab-case.html/.css` | — | — | `kebab-case` classes/CSS custom props | — |
| **Apple Config** | Standard Apple names | — | — | `UPPER_SNAKE_CASE` xcconfig; exact Apple plist keys | — |

### Handling Legacy Typos in This Repo
- **Known legacy identifiers** exist: `privligeLevel`, `rallieNames`, `WaversView.kt`.
  - **Database columns & API JSON keys** must **always** use the real spelling via `@SerialName("privilege_level")` / `CodingKeys` (`case privligeLevel = "privilege_level"`).
  - **Do not** introduce new misspelled names (`Waivers`, never `Wavers`; `privilegeLevel`, never `privligeLevel` in new types/functions).
  - Rename existing legacy identifiers **only** as a coordinated cross-platform refactor (keeping serialization keys unchanged).
- **Zero profane or joke identifiers**: Every name must be descriptive, professional, and store-review safe.

---

## 2. Kotlin (`.kt`) — KMP, Android, Desktop, Web
- **Indentation**: 4 spaces; trailing newline at EOF; organize imports alphabetically with no wildcards where practical.
- **Immutability first**: Prefer `val` over `var`; expose read-only `StateFlow<T>`/`List<T>` publicly and keep `MutableStateFlow`/`MutableList` private with a `_` prefix (e.g., `_uiState` / `uiState`).
- **Null safety**: Avoid `!!`. Use safe calls (`?.`), Elvis (`?:`), `let`, or explicit validation with clear errors.
- **Serialization**: Annotate network DTOs with `@Serializable` and map every `snake_case` DB column with `@SerialName("snake_case")`. Never use `JsonElement.toString()` to extract strings — use `.jsonPrimitive.contentOrNull`.
- **Compose**:
  - `@Composable` functions returning `Unit` use `PascalCase`; functions returning values use `camelCase`.
  - Pass `modifier: Modifier = Modifier` as the first optional parameter.
  - Keep composables small, stateless where possible, and free of side effects outside `LaunchedEffect`/`DisposableEffect`.
- **KMP `expect`/`actual`**: Keep `commonMain` free of platform imports. Match signatures identically across `androidMain`, `iosMain`, `jvmMain`, `jsMain`, and `wasmJsMain`.
- **Documentation**: Use KDoc (`/** ... */`) on public models, repositories, and non-trivial helpers.

## 3. Gradle Kotlin DSL (`.kts`) & Version Catalog (`libs.versions.toml`)
- Keep all dependency versions and plugin coordinates in `gradle/libs.versions.toml` using `kebab-case` aliases (e.g., `firebase-messaging`).
- Prefer `alias(libs.plugins.*)` and `libs.*` references instead of hardcoded coordinate strings.
- Read secrets/signing values from `local.properties` or `System.getenv(...)` using null-safe checks.

## 4. Swift (`.swift`) — Pure SwiftUI iOS
- **Indentation**: 4 spaces; follow Swift API Design Guidelines (clarity at the point of use, omit needless words).
- **Value vs Reference**: Prefer `struct` for models and SwiftUI `View`s; use `final class` for `ObservableObject` ViewModels/managers.
- **Safety**: Avoid force-unwrapping (`!`) and `try!` on runtime/network/user data. Use `guard let`, `if let`, and typed `do { try ... } catch`.
- **Concurrency**: Prefer `async`/`await` and structured `Task` over nested callbacks. Mark UI-mutating ViewModels and state updates with `@MainActor`.
- **SwiftUI state**: `@State` for local value state (always `private`), `@StateObject` for ViewModel ownership, `@ObservedObject` for injected ViewModels, `@Binding` for two-way child bindings.
- **JSON Mapping**: Use `Codable` with explicit `enum CodingKeys: String, CodingKey` mapping `snake_case` Supabase columns to `camelCase` Swift properties.
- **Access control**: Mark internal view helpers and local state `private`.
- **Docs**: Use `///` doc comments for public structs, protocols, and non-obvious helper methods.

## 5. SQL / PostgreSQL / Supabase (`.sql`)
- **Migration filenames**: Prefix with zero-padded sequence numbers: `NNN_descriptive_snake_case.sql` (e.g., `003_add_reports_indexes.sql`).
- **Keywords**: `UPPERCASE` (`SELECT`, `CREATE TABLE IF NOT EXISTS`, `ALTER TABLE`, `POLICY`, `SECURITY DEFINER`).
- **Identifiers**: `snake_case` for tables, columns, indexes, functions, and triggers.
- **Idempotency**: Use `IF NOT EXISTS` / `CREATE OR REPLACE` / `DROP POLICY IF EXISTS` where safe so migrations re-run cleanly.
- **RLS & Security**:
  - Enable Row-Level Security (`ALTER TABLE ... ENABLE ROW LEVEL SECURITY;`) on every new user-data table.
  - For `SECURITY DEFINER` functions, always set `SET search_path = public;` and verify `auth.uid()` / caller role explicitly.
- **Foreign keys & indexes**: Index foreign keys and commonly filtered columns (`group_id`, `user_id`, `created_at`).

## 6. TypeScript (`.ts`) — Supabase Edge Functions (Deno)
- **Strict typing**: Avoid `any`; validate request bodies explicitly (`typeof body.field === "string"`).
- **Formatting**: 2-space indentation, double quotes, semicolons, `async`/`await` with explicit `try`/`catch`.
- **Variables**: `const` by default; `let` only when reassigned; never `var`.
- **Security**: Verify caller JWT via `Authorization` header before instantiating or using `SUPABASE_SERVICE_ROLE_KEY`. Always return clean JSON error responses with proper HTTP status codes (`400`, `401`, `403`, `500`) and CORS headers.
- **Error narrowing**: Check `err instanceof Error ? err.message : "Internal server error"`.

## 7. Android XML (`.xml`)
- 4-space indentation; UTF-8 header (`<?xml version="1.0" encoding="utf-8"?>`).
- Externalize user-visible strings to `res/values/strings.xml` (`snake_case` keys).
- Never disable backup rules or export components (`android:exported="true"`) unnecessarily.

## 8. Web Assets (`.html`, `.css`, `nginx.conf`) & `Dockerfile`
- HTML: Semantic tags, 2-space indent, explicit `lang`, viewport meta, and descriptive `<title>`.
- CSS: 2-space indent, `kebab-case` classes and custom properties, mobile-first/responsive rules.
- `nginx.conf` / `Dockerfile`: Keep strict Content-Security-Policy (CSP), proper gzip/cache headers, multi-stage Docker builds, and non-root execution where feasible.

## 9. Apple Config (`.plist`, `.xcconfig`, `.entitlements`, `.xcprivacy`)
- Never commit secrets in `Config.xcconfig` — keep credentials in gitignored `Secrets.xcconfig`.
- Keep XML plists valid and properly indented; verify key names against Apple documentation (`ITSAppUsesNonExemptEncryption`, `NSPrivacyAccessedAPITypes`, `aps-environment`).

## 10. Markdown (`.md`)
- Use clear heading hierarchy (`#`, `##`, `###`), fenced code blocks with language tags, relative links for repo files, and concise checklists (`- [ ]` / `- [x]`).
