---
description: Rules preventing Android runtime slowdowns, OOMs, Compose recomposition churn, reflection hazards, and Realtime/network leaks.
---

# Android Runtime Performance & Logic Safety Rules

Apply these rules across `androidApp/`, `shared/src/androidMain/`, and `shared/src/commonMain/` Compose/Kotlin code running on Android.

## 1. Zero Hidden-API Reflection
- **Never** call `Class.forName("android.app.ActivityThread")` or similar hidden-API reflection in caches, calendar helpers, or utilities. On Android 15/16 and under R8, it incurs overhead and risks silent fallback to slower temp/prefs storage.
- Always pass/use the `Application` context initialized in `NASRallyApplication.onCreate()`.

## 2. Main Thread & Coroutine Discipline
- Never run disk I/O, network requests, JSON serialization of large payloads, or bitmap decoding/compression on `Dispatchers.Main` or directly inside a `@Composable` body.
- Dispatch blocking/heavy work to `Dispatchers.IO` or `Dispatchers.Default` using structured concurrency (`viewModelScope`, `rememberCoroutineScope`, `LaunchedEffect`).
- Always close streams (`InputStream`, `OutputStream`, `Cursor`) with `.use { ... }`.
- Never swallow `CancellationException` in broad `catch (e: Exception)` blocks — rethrow `CancellationException` so cancelled coroutines stop immediately instead of leaking work.

## 3. Database & Network Efficiency (Supabase)
- **Use server-side counts**: Query attendee/row counts with `Count.EXACT` and `head = true` instead of downloading every row just to call `.size`.
- **Paginate large lists**: Group chat must load in pages (e.g., 50 messages per page) with a scroll-to-top or explicit trigger for older messages — never fetch unbounded message history on open.
- **Avoid duplicate fetches**: Key `LaunchedEffect(key)` carefully so recompositions do not re-fire identical Supabase queries or double-submit requests.
- **Parse JSON cleanly**: Use `element?.jsonPrimitive?.contentOrNull` rather than `.toString()` (which yields quoted JSON strings like `"\"John\""` and triggers fragile string-stripping hacks).
- **Avoid expensive image serialization**: On Web/Wasm/KMP bridges, never convert multi-MB `ByteArray`s into comma-separated decimal strings (`Array.from(bytes).join(',')`). Pass raw bytes/typed arrays or Base64 when unavoidable.

## 4. Realtime Channel Lifecycle
- Every Supabase Realtime channel (`messages`, `read_receipts`, etc.) subscribed in a ViewModel or screen **must** be unsubscribed/removed in `onCleared()` or `DisposableEffect`'s `onDispose { ... }`.
- Filter `read_receipts` and message Realtime subscriptions by `group_id` so the client does not deserialize and process events for unrelated groups.
- Avoid creating duplicate subscriptions for the same group on configuration change or tab switches.

## 5. Compose Rendering & Recomposition Performance
- Provide stable `key = { item.id }` lambdas to `LazyColumn` / `LazyRow` `items(...)` so list updates do not recompose or reset scroll state for unchanged items.
- Use `derivedStateOf { ... }` for values computed from rapidly changing scroll/animation/input state.
- Wrap expensive sorting, filtering, or formatting inside `remember(deps) { ... }`.
- Keep `@Composable` functions pure: **no** ViewModel construction, network calls, or disk reads inline in the composable body — hoist state cleanly.
- Use `Modifier.rotate(...)` only when genuinely required by image EXIF orientation (never hardcode `.rotate(90f)` on upright ID images).

## 6. Image Memory & Caching Hygiene
- **Resize and compress before upload and decode**: Cap uploaded photos (IDs, profile pictures, rally logos) at a sensible max dimension (e.g., `1600px`) and compress (JPEG ~0.85 or optimized PNG) to prevent `OutOfMemoryError`, slow uploads, and high RAM usage.
- Decode images with target bounds (`inSampleSize` / Compose image loader sizing) rather than loading full multi-megapixel bitmaps into memory for thumbnails.
- Enforce **TTL** on cached profile images (e.g., 24h) and always use `CacheVersion.versionedKey(...)` consistently across targets.
- Use cached image composables (`CachedRallyLogoImage`, `CachedProfileImage`) instead of raw uncached fetches.

## 7. Input & Event Handling
- Filter `onKeyEvent` checks explicitly by `keyEvent.type == KeyEventType.KeyUp` (or `KeyDown` + returning `true` to consume) so Enter does not trigger duplicate `sendMessage` / `login` calls.
- Disable action buttons (`Join`, `Submit`, `Delete`) while an in-flight request is running or when the state is already satisfied (e.g., already joined / request pending).
