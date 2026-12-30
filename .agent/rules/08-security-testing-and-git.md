---
description: Additional essential engineering rules: security & secrets, error handling, automated testing, CI/CD, and verification before completion.
---

# Security, Error Handling, Testing & Delivery Rules

## 1. Security & Secrets Management
- **Never commit or hardcode secrets**: No API keys, Supabase service-role keys, keystore files/passwords, APNs `.p8` keys, or private tokens in source code, `build.gradle.kts`, `Config.xcconfig`, or logs.
- Use `local.properties`, CI environment variables, gitignored `Secrets.xcconfig`, or Supabase Edge Function secrets (`Deno.env.get(...)`).
- **Zero PII in logs**: Never log passwords, JWTs, government ID image bytes, phone numbers, or full user records.
- **Validate untrusted input**: Trim, validate length/format, and check authorization on both client (UX) and server (security).

## 2. Error Handling & User-Facing Feedback
- **Never silently swallow errors**: Surface meaningful, user-friendly feedback (toast/snackbar/alert/inline banner) for failed auth, uploads, join requests, calendar exports, and deletions.
- **Do not leak raw technical stack traces or backend internals** directly to end users — map common auth/network errors to clear human-readable messages.
- **Guard destructive actions**: Always require an explicit confirmation dialog before irreversible actions (deleting a rally, deleting a user, deleting your own account). Keep destructive buttons visually distinct and separated from routine buttons like Logout.

## 3. Automated Testing
- Replace placeholder tests (`assertEquals(3, 1 + 2)` in `SharedLogic*Test.kt`) with meaningful tests when touching core logic.
- Prioritize unit test coverage for:
  - Auth error mapping and email-confirmation / password-reset state parsing
  - `PersonInfo` / DTO JSON serialization (`@SerialName("privilege_level")`, nullable fields, `jsonPrimitive.contentOrNull`)
  - Profanity filtering, blocked-user filtering, and chat pagination logic
  - Waiver pending vs signed state transitions
  - Account deletion cache-clearing behavior

## 4. CI/CD, Docker & Web Deployment
- When modifying `webApp/**`, `nginx.conf`, or `Dockerfile`, verify `.github/workflows/docker-build.yml` path triggers include those paths so web deployments build automatically.
- Keep `nginx.conf` CSP, caching, and SPA fallback rules aligned with any new origins, assets, or Edge Functions used by the Web app.

## 5. Verification Before Finishing
- **Never claim a change is fixed or ready without verifying**:
  - Kotlin/Android/Desktop/Web changes: Run the relevant Gradle build/compile/test task (e.g., `./gradlew :shared:jvmTest` or `:androidApp:compileDebugKotlin` / `:androidApp:bundleRelease` when applicable).
  - Swift/iOS changes: Confirm syntax/Xcode build (when on macOS with Xcode) and inspect touched `project.pbxproj` / plist edits carefully.
  - Supabase SQL/Edge Functions: Check SQL idempotency, RLS coverage, and TypeScript types.
- **Minimal, focused diffs**: Change only what the task requires; do not reformat unrelated files or break existing working platforms.
- Report any unrun checks or environment blockers honestly (e.g., if Xcode signing or Supabase CLI is unavailable).
