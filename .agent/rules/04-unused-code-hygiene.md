---
description: Rules preventing dead, unused, commented-out, or leftover code, dependencies, and debug artifacts across the entire repo.
---

# Unused & Dead Code Hygiene Rules

Keep every module lean, readable, and free of leftover experiments.

## 1. Remove Unused Code Immediately (After Verifying References)
When editing a file, clean up any dead artifacts within your scope — **always search references across all modules (`androidApp`, `desktopApp`, `webApp`, `shared`, `iosApp`, `supabase`) before deleting**:
- Unused imports and redundant qualifiers
- Unused local variables, function parameters, class properties, and `@State` fields (e.g., unused `imageSelection` state that isn't wired to a picker)
- Dead data models, DTOs, and repository methods (e.g., `SensitiveInfoRow`, `loadSensitiveInfo`, `saveSensitiveInfo`)
- Unreachable branches, always-true/always-false conditionals, and duplicate `if/else` view bodies
- Dead files and orphaned `expect`/`actual` stubs that are no longer called anywhere

## 2. Zero Commented-Out Code
- Do **not** leave blocks of commented-out code in commits or edits. Git history preserves old implementations.
- Keep comments strictly for *why* a non-obvious decision, workaround, or platform constraint exists — never *what* obvious code does.

## 3. Clean Up Debug Leftovers
- Remove temporary `print(...)`, `println(...)`, `Log.d(...)`, `console.log(...)`, and hardcoded test payloads before finishing a task.
- Replace console-only error or cooldown messages (e.g., `print("Cooldown active")` in Swift) with proper user-facing feedback when the user initiated the action.
- Do not leave production views named with `Mock*`, `Temp*`, `Test*`, or `Old*` prefixes (e.g., rename `MockIDSheet` -> `SubmittedIDSheet`).

## 4. Prune Unused Dependencies
- Before adding a library to `gradle/libs.versions.toml` or Swift Package Manager (`project.pbxproj`), confirm it is actively imported and necessary.
- Remove unused Gradle dependencies and unused SPM products — especially heavy or `*-Beta` SDKs (on iOS, keep only `FirebaseCore` and `FirebaseMessaging`).
- Avoid adding duplicate libraries that solve the same problem across modules.

## 5. Do Not Over-Engineer or Leave Unused Scaffolding
- Do not create empty wrapper classes, speculative interfaces, unused feature flags, or "future-proofing" helpers that have no caller in the current task.
- Do not add placeholder tests like `assertEquals(3, 1 + 2)` — write real tests or leave them out until real behavior is tested.
