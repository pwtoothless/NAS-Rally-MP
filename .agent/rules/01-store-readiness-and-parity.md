---
description: Rules derived from STORE_READINESS_AND_PARITY_AUDIT.md covering UGC moderation, privacy/legal accuracy, account deletion, RLS, and cross-platform feature parity.
---

# Store Readiness & Cross-Platform Parity Rules

Source of truth: [STORE_READINESS_AND_PARITY_AUDIT.md](../../STORE_READINESS_AND_PARITY_AUDIT.md).

## 1. User-Generated Content (UGC) Moderation (Both Stores)
- Any surface displaying user-generated text or profiles (chat messages, bios, Instagram handles, car models, display names) must support:
  - **Report Message** and **Report User** actions backed by the Supabase `reports` table.
  - **Block User** backed by `blocked_users` so blocked users' messages and profiles are immediately hidden for the blocking user.
  - **Admin Moderation**: Ability for verified Admins to delete offending messages and suspend/ban abusive users.
  - **Profanity / Objectionable Content Filtering**: Client-side filter (`ProfanityFilter` / equivalent) paired with server-side database triggers (`002_rls_and_profanity_triggers.sql`).
- `TOSView` must explicitly state zero tolerance for objectionable content and abusive behavior with clear reporting/contact instructions.

## 2. Privacy Policy, Terms & Data Accuracy
- Keep `privacy-policy.md` and `terms_of_service.md` strictly accurate to actual app behavior:
  - **Do not** claim GPS/location tracking, SMS OTP/marketing, or mobile web beacons if not implemented.
  - **Explicitly disclose** all real data collected: email, name, phone number, Instagram handle, car model, bio, profile photo, government-issued ID photo, chat messages & read receipts, push tokens (APNs/FCM), and third-party AI processing via `ai-summarization`.
- Both **Privacy Policy** and **Terms of Service** must be accessible via clickable links:
  1. Before/during account creation (`LoginView` / `SignupView` / `AuthView` / `WebAuthView`), and
  2. Inside Settings on every platform (`Settings.swift`, `SettingsView.kt`, `WebSettingsView`).

## 3. Financial & PCI Compliance
- **Never** add, revive, or reference raw credit card/CVV/expiration models (`SensitiveInfoRow`, `sensitiveInfo`, `loadSensitiveInfo`, `saveSensitiveInfo`).
- If paid rally registration (`event_cost`) is implemented in the future, use a PCI-compliant processor (Stripe, Apple Pay, Google Play Billing as required by store policy).

## 4. Complete Account Deletion
- Account deletion must scrub/delete user PII across:
  - `auth.users` / `profiles`
  - Storage objects: `Profile Pictures/<USER_ID>/images/profile.jpg` and `User-IDs/<USER_ID>/userid.png`
  - `device_tokens`, `rally_requests`, `group_members`
  - Client-side caches (`UserDefaults`, `CacheManager`, `MemoryImageCache`, `LocalCache`, `LocalDiskCache`)
- Only retain legally mandated records (e.g., `signed_waivers` audit proof) where required.
- Always reference the real column name `"privilege_level"` — **never** `"privligeLevel"` — in SQL, RPCs, or fallback updates.

## 5. Server-Side Authorization (RLS)
- Client-side role checks (`privilege_level == "Admin"`) are **UI convenience only**.
- Every sensitive operation must be protected by Supabase RLS policies or verified JWT + role checks inside Edge Functions/RPCs:
  - `User-IDs` storage access (Admins or owning user only)
  - `privilege_level` updates (Admins only)
  - `rallies`, `groups`, `waivers` mutations (Admins only)
  - `delete_user_account` on another user (Admins only)
  - `device_tokens`, `rally_requests`, `signed_waivers`, and group `messages` scoped to owner/member

## 6. Cross-Platform Feature Parity Mandate
When adding or modifying a user-facing feature, account for all active targets (**iOS SwiftUI**, **Android Compose**, **Desktop JVM**, **Web Wasm/JS**):
- If a feature is intentionally omitted on a platform (e.g., camera capture on Desktop without webcam), adapt or hide the control cleanly rather than showing a broken button.
- Do not introduce new spelling typos (e.g., always use `"Waivers"`, never `"Wavers"`).
- Track parity across these key areas when touching them:
  - Auth: Forgot Password flow, email confirmation state (`session == null`), user-friendly error messages.
  - Media: Profile photo upload, image compression/resizing (max 1600px) before upload, TTL on profile image cache (e.g., 24h).
  - Home: Consistent AI Summary TTL, `"Beta"` / AI accuracy disclaimer, visible cooldown feedback.
  - Rallies: Disable Join when already joined, display `"Request Pending"` status, live attendee count, calendar export with user feedback.
  - Chat: Wire `ActiveChatTracker` on appear/disappear/group change, reset unread counts, pagination for older messages, proper Realtime channel cleanup, in-app banner support.
  - Admin: Rally logo upload + date pickers + delete confirmation on all platforms, upright ID preview, filter `"Removed"` accounts from Roles/Add-People, group lookup by `rally.id`, clean cascade deletion (including `read_receipts` and `RallyLogos`).
  - Cache: Use `CacheVersion.versionedKey(...)` consistently across all platforms.
- Update [STORE_READINESS_AND_PARITY_AUDIT.md](../../STORE_READINESS_AND_PARITY_AUDIT.md) checkboxes when completing audited items.
