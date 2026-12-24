package com.nasrally.nasrally

import androidx.compose.ui.graphics.ImageBitmap
import com.nasrally.nasrally.shared.BuildKonfig
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.providers.builtin.Email
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Count
import io.github.jan.supabase.realtime.Realtime
import io.github.jan.supabase.storage.Storage
import io.github.jan.supabase.storage.storage
import io.ktor.client.HttpClient
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.client.statement.HttpResponse
import io.ktor.client.statement.bodyAsBytes
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpHeaders
import io.ktor.util.toUpperCasePreservingASCIIRules
import kotlin.time.Clock
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put
import org.jetbrains.compose.resources.decodeToImageBitmap


/**
 * Main Supabase client instance configured with Auth, Postgrest, Realtime, and Storage modules.
 */
val supabase = createSupabaseClient(
    supabaseUrl = "https://api-nas-rally.mayflower-paradise.us",
    supabaseKey = BuildKonfig.SERVICE_KEY
) {
    install(Auth)
    install(Postgrest)
    install(Realtime)
    install(Storage)
}

/**
 * Fetches the currently authenticated user's profile information.
 *
 * @return [PersonInfo] profile if authenticated; `null` otherwise.
 */
suspend fun fetchCurrentProfile(): PersonInfo? {
    try {
        supabase.auth.awaitInitialization()
    } catch (e: Exception) {
        println("Error awaiting auth initialization: ${e.message}")
    }
    val session = supabase.auth.currentSessionOrNull() ?: return null
    val user = session.user ?: return null
    val userName = user.userMetadata?.get("name")?.jsonPrimitive?.contentOrNull ?: user.email ?: "User"
    return loadPersonInfo(user.id) ?: loadPersonInfoOrCreateDefault(user.id, userName)
}

/**
 * Loads [PersonInfo] profile from Supabase `profiles` table for [userId].
 *
 * @param userId Unique user ID.
 * @return [PersonInfo] if found; `null` if profile query fails or doesn't exist.
 */
suspend fun loadPersonInfo(userId: String): PersonInfo? {
    return try {
        val row = supabase.from("profiles")
            .select {
                filter {
                    eq("id", userId)
                }
            }
            .decodeSingleOrNull<SupabasePersonRow>() ?: return null

        @Serializable
        data class ParticipantRow(val rally_id: String)

        val participantRows = try {
            supabase.from("rally_participants")
                .select(Columns.raw("rally_id")) {
                    filter {
                        eq("user_id", userId)
                    }
                }
                .decodeList<ParticipantRow>()
        } catch (_: Exception) {
            emptyList()
        }

        val rallyIds = participantRows.map { it.rally_id }
        val rallieNames = if (rallyIds.isNotEmpty()) {
            @Serializable
            data class RallyNameRow(val id: String, val name: String)

            try {
                supabase.from("rallies")
                    .select(Columns.raw("id, name")) {
                        filter {
                            isIn("id", rallyIds)
                        }
                    }
                    .decodeList<RallyNameRow>()
                    .map { it.name }
            } catch (_: Exception) {
                emptyList()
            }
        } else {
            emptyList()
        }

        row.toPersonInfo(ralliesJoined = rallieNames.size, rallieNames = rallieNames)
    } catch (e: Exception) {
        println("Error loading person info: ${e.message}")
        null
    }
}

/**
 * Loads existing profile or creates a default profile row if missing.
 *
 * @param userId Unique user ID.
 * @param name Default name string.
 * @return [PersonInfo] instance.
 */
suspend fun loadPersonInfoOrCreateDefault(userId: String, name: String): PersonInfo {
    val existing = loadPersonInfo(userId)
    if (existing != null) return existing

    val newPerson = NewSupabasePersonRow(
        id = userId,
        name = name,
        theme = "Auto",
        bio = "",
        privligeLevel = "User",
        tos = false
    )

    return try {
        supabase.from("profiles").upsert(newPerson)
        loadPersonInfo(userId) ?: PersonInfo(id = userId, name = name)
    } catch (_: Exception) {
        PersonInfo(id = userId, name = name)
    }
}

private fun friendlyAuthError(raw: String?, fallback: String): String {
    val msg = raw ?: return fallback
    return when {
        msg.contains("Invalid login credentials", ignoreCase = true) -> "Invalid email or password."
        msg.contains("Email not confirmed", ignoreCase = true) -> "Please confirm your email address before logging in."
        msg.contains("User already registered", ignoreCase = true) || msg.contains("already been registered", ignoreCase = true) ->
            "An account with this email already exists."
        msg.contains("Password should be at least", ignoreCase = true) ->
            "Password must be at least 6 characters long."
        msg.contains("Unable to validate email", ignoreCase = true) -> "Please enter a valid email address."
        msg.contains("network", ignoreCase = true) || msg.contains("timeout", ignoreCase = true) ->
            "Network error. Please check your internet connection and try again."
        else -> fallback
    }
}

/**
 * Authenticates user via email and password against Supabase Auth.
 *
 * @param emailInput User email address.
 * @param passwordInput User password.
 * @return [AuthResult] containing profile on success or error message on failure.
 */
suspend fun login(emailInput: String, passwordInput: String): AuthResult {
    return try {
        supabase.auth.signInWith(Email) {
            email = emailInput.trim()
            password = passwordInput
        }
        val user = supabase.auth.currentUserOrNull()
            ?: return AuthResult.Failure("Failed to retrieve user after login.")
        val userName = user.userMetadata?.get("name")?.jsonPrimitive?.contentOrNull ?: emailInput.trim()
        val personInfo = loadPersonInfoOrCreateDefault(user.id, userName)
        if (personInfo.privligeLevel == "Removed" || personInfo.privligeLevel == "Suspended") {
            runCatching { supabase.auth.signOut() }
            return AuthResult.Failure("This account has been suspended or removed. Contact ${LegalLinks.SUPPORT_EMAIL} for assistance.")
        }
        AuthResult.Success(personInfo)
    } catch (e: Exception) {
        println("Login failed: ${e.message}")
        AuthResult.Failure(friendlyAuthError(e.message, "Login failed. Please check your credentials."))
    }
}

/**
 * Registers a new account via email/password and initializes user profile in database.
 *
 * @param nameInput Full name.
 * @param emailInput Email address.
 * @param passwordInput Password.
 * @return [AuthResult] outcome.
 */
suspend fun signup(nameInput: String, emailInput: String, passwordInput: String): AuthResult {
    if (ProfanityFilter.containsObjectionableContent(nameInput)) {
        return AuthResult.Failure("Display name contains objectionable content.")
    }
    return try {
        supabase.auth.signUpWith(Email) {
            email = emailInput.trim()
            password = passwordInput
            data = buildJsonObject {
                put("name", nameInput.trim())
            }
        }
        val session = supabase.auth.currentSessionOrNull()
        val user = supabase.auth.currentUserOrNull()
        if (session == null || user == null) {
            return AuthResult.Failure("Account created. Please check your email to confirm your account before logging in.")
        }

        val newPerson = NewSupabasePersonRow(
            id = user.id,
            name = nameInput.trim(),
            theme = "Auto",
            bio = "",
            privligeLevel = "User",
            tos = false
        )

        supabase.from("profiles").upsert(newPerson)
        val personInfo = loadPersonInfo(user.id) ?: loadPersonInfoOrCreateDefault(user.id, nameInput.trim())
        AuthResult.Success(personInfo)
    } catch (e: Exception) {
        println("Signup failed: ${e.message}")
        AuthResult.Failure(friendlyAuthError(e.message, "Signup failed. Please try again."))
    }
}

/**
 * Logs out current user session and clears in-memory notification state.
 */
suspend fun logout() {
    try {
        supabase.auth.signOut()
    } catch (e: Exception) {
        println("Logout failed: ${e.message}")
    }
}

/**
 * Updates the currently authenticated user's password.
 */
suspend fun changePassword(newPassword: String): String? {
    return try {
        supabase.auth.updateUser {
            password = newPassword
        }
        null
    } catch (e: Exception) {
        println("Change password failed: ${e.message}")
        friendlyAuthError(e.message, "Failed to update password. Please try again.")
    }
}

@Serializable
private data class AdminPasswordResetResp(
    val temporary_password: String? = null,
    val error: String? = null
)

@Serializable
private data class ProfileScrubUpdateRow(
    @SerialName("privilege_level") val privilegeLevel: String,
    val name: String,
    val bio: String,
    @SerialName("insta_handle") val instaHandle: String,
    @SerialName("car_model") val carModel: String,
    @SerialName("phone_number") val phoneNumber: String,
    val tos: Boolean
)

/**
 * Calls the `admin-reset-password` Edge Function so an Admin can set a temporary password
 * after verifying a user's identity out-of-band.
 */
suspend fun adminResetUserPassword(targetUserId: String, requestedPassword: String? = null): Result<String> {
    val session = supabase.auth.currentSessionOrNull()
        ?: return Result.failure(IllegalStateException("Not logged in"))
    val client = HttpClient()
    return try {
        val payload = buildJsonObject {
            put("target_user_id", targetUserId)
            if (!requestedPassword.isNullOrBlank()) {
                put("temporary_password", requestedPassword)
            }
        }
        val response: HttpResponse = client.post("https://api-nas-rally.mayflower-paradise.us/functions/v1/admin-reset-password") {
            header(HttpHeaders.Authorization, "Bearer ${session.accessToken}")
            header(HttpHeaders.ContentType, "application/json")
            setBody(payload.toString())
        }
        val bodyText = response.bodyAsText()
        val parsed = runCatching { Json.decodeFromString<AdminPasswordResetResp>(bodyText) }.getOrNull()
        if (response.status.value in 200..299 && parsed?.temporary_password != null) {
            Result.success(parsed.temporary_password)
        } else {
            Result.failure(IllegalStateException(parsed?.error ?: "Server error (${response.status.value})"))
        }
    } catch (e: Exception) {
        Result.failure(e)
    } finally {
        client.close()
    }
}

/**
 * Deletes user account via RPC function (scrubbing PII, storage objects, tokens, and auth credentials)
 * and clears all local caches.
 *
 * @param userId Target user ID to delete.
 */
suspend fun deleteUserAccount(userId: String) {
    if (userId.isBlank() || userId == PersonInfo.TEST_USER_ID) return
    val upperId = userId.uppercase()

    // Best-effort client storage cleanup before RPC deletes auth
    runCatching {
        supabase.storage.from("Profile Pictures").delete("$upperId/images/profile.jpg")
    }
    runCatching {
        supabase.storage.from("User-IDs").delete("$upperId/userid.png")
    }

    try {
        supabase.postgrest.rpc("delete_user_account", buildJsonObject { put("target_user_id", userId) })
    } catch (e: Exception) {
        println("RPC delete_user_account failed: ${e.message}, falling back to profile status update.")
        try {
            supabase.from("profiles").update(
                ProfileScrubUpdateRow(
                    privilegeLevel = "Removed",
                    name = "Deleted User",
                    bio = "",
                    instaHandle = "",
                    carModel = "",
                    phoneNumber = "",
                    tos = false
                )
            ) {
                filter { eq("id", userId) }
            }
        } catch (ex: Exception) {
            println("Fallback profile update failed: ${ex.message}")
        }
    }

    invalidateCachedProfileImage(userId)
    LocalDiskCache.remove("id_$upperId.png")
    LocalCache.clearAll()
    logout()
}

/** Theme update row container. */
@Serializable
data class SupabaseThemeUpdateRow(
    val theme: String
)

/**
 * Updates user theme preference in database.
 */
suspend fun updateTheme(userId: String, theme: String) {
    if (userId == PersonInfo.TEST_USER_ID) return
    try {
        supabase.from("profiles")
            .update(SupabaseThemeUpdateRow(theme = theme)) {
                filter {
                    eq("id", userId)
                }
            }
    } catch (e: Exception) {
        println("Error updating theme: ${e.message}")
    }
}

/** Terms of Service update row container. */
@Serializable
data class SupabaseTOSUpdateRow(
    val tos: Boolean
)

/**
 * Updates Terms of Service acceptance state in database.
 */
suspend fun updateTOS(userId: String, tos: Boolean) {
    if (userId == PersonInfo.TEST_USER_ID) return
    try {
        supabase.from("profiles")
            .update(SupabaseTOSUpdateRow(tos = tos)) {
                filter {
                    eq("id", userId)
                }
            }
    } catch (e: Exception) {
        println("Error updating TOS: ${e.message}")
    }
}

/**
 * Updates profile detail fields in database.
 */
suspend fun updateProfile(person: PersonInfo) {
    if (person.isTestUser) return
    if (ProfanityFilter.containsObjectionableContent(person.name) ||
        ProfanityFilter.containsObjectionableContent(person.bio) ||
        ProfanityFilter.containsObjectionableContent(person.instaHandle) ||
        ProfanityFilter.containsObjectionableContent(person.carModel)
    ) {
        throw IllegalArgumentException("Profile text contains objectionable content and cannot be saved.")
    }
    val updateData = SupabaseProfileUpdateRow(
        name = person.name,
        bio = person.bio,
        instaHandle = person.instaHandle,
        carModel = person.carModel,
        phoneNumber = person.phoneNumber
    )
    supabase.from("profiles")
        .update(updateData) {
            filter {
                eq("id", person.id)
            }
        }
}

/** AI summaries opt-in/opt-out update row. */
@Serializable
data class SupabaseAISummariesUpdateRow(
    @SerialName("ai_summaries_enabled") val aiSummariesEnabled: Boolean
)

/**
 * Persists user preference for OpenRouter AI notification summaries.
 */
suspend fun updateAISummariesEnabled(userId: String, enabled: Boolean) {
    if (userId == PersonInfo.TEST_USER_ID) return
    try {
        supabase.from("profiles")
            .update(SupabaseAISummariesUpdateRow(aiSummariesEnabled = enabled)) {
                filter { eq("id", userId) }
            }
    } catch (e: Exception) {
        println("Error updating AI summaries preference: ${e.message}")
    }
}

/**
 * Uploads compressed profile picture bytes to `Profile Pictures/<UPPER_ID>/images/profile.jpg`
 * and invalidates local caches.
 */
suspend fun uploadProfileImage(userId: String, bytes: ByteArray): Result<Unit> {
    if (userId.isBlank() || userId == PersonInfo.TEST_USER_ID) {
        return Result.failure(IllegalStateException("Test user cannot upload profile images."))
    }
    return try {
        val path = "${userId.toUpperCasePreservingASCIIRules()}/images/profile.jpg"
        supabase.storage.from("Profile Pictures").upload(path, bytes) {
            upsert = true
        }
        invalidateCachedProfileImage(userId)
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error uploading profile image: ${e.message}")
        Result.failure(e)
    }
}

/**
 * Obtains public HTTP URL for user profile picture in Supabase Storage.
 */
fun getProfileImageURL(userId: String): String? {
    if (userId.isBlank()) return null
    return try {
        supabase.storage.from("Profile Pictures").publicUrl("${userId.uppercase()}/images/profile.jpg")
    } catch (e: Exception) {
        println("Error getting public URL for profile picture: ${e.message}")
        null
    }
}

/**
 * Obtains public HTTP URL for rally event logo in Supabase Storage.
 */
fun getRallyImageURL(name: String): String {
    return supabase.storage.from("RallyLogos").publicUrl("$name.png")
}

/**
 * Fetches pending and signed waivers for [userId].
 */
suspend fun fetchUserWaivers(userId: String): UserWaiversResult {
    return try {
        val allWaivers: List<Waiver> = supabase.from("waivers")
            .select(Columns.raw("id, waiver_name, waiver_content, rallies!inner(name, rally_participants!inner(user_id))")) {
                filter {
                    eq("rallies.rally_participants.user_id", userId)
                }
            }
            .decodeList<Waiver>()

        val signedRows: List<SignedWaiverRow> = try {
            supabase.from("signed_waivers")
                .select {
                    filter {
                        eq("user_id", userId)
                    }
                }
                .decodeList<SignedWaiverRow>()
        } catch (_: Exception) {
            emptyList()
        }

        val signedSet = signedRows.map { it.waiverId }.toSet()
        val pending = allWaivers.filter { !signedSet.contains(it.id) }
        val signed = allWaivers.filter { signedSet.contains(it.id) }

        UserWaiversResult(pending = pending, signed = signed)
    } catch (e: Exception) {
        println("Fetch waivers failed: ${e.message}")
        UserWaiversResult(pending = emptyList(), signed = emptyList())
    }
}

/**
 * Downloads user identity card document image bytes from Supabase Storage.
 */
suspend fun fetchUserIDImageData(userId: String): ByteArray? {
    return try {
        supabase.storage.from("User-IDs").downloadAuthenticated("${userId.toUpperCasePreservingASCIIRules()}/userid.png")
    } catch (e: Exception) {
        println("Download ID image failed: ${e.message}")
        null
    }
}

private val imageHttpClient = HttpClient()

/**
 * Fetches and caches rally logo image bytes on local disk with 7-day expiration.
 */
suspend fun getCachedRallyLogoData(name: String): ByteArray? {
    if (name.isBlank()) return null
    val sanitized = name.replace("[^a-zA-Z0-9_-]".toRegex(), "_")
    val key = "rally_logo_$sanitized.png"
    val tsKey = "ts_rally_logo_$sanitized"
    val lastTs = LocalDiskCache.getTimestamp(tsKey)
    val now = Clock.System.now().toEpochMilliseconds()
    val oneWeekMs = 7 * 24 * 60 * 60 * 1000L

    if (lastTs != null && (now - lastTs < oneWeekMs)) {
        val cached = LocalDiskCache.getBytes(key)
        if (cached != null && cached.isNotEmpty()) {
            try {
                cached.decodeToImageBitmap()
                return cached
            } catch (_: Exception) {
                LocalDiskCache.remove(key)
            }
        }
    }

    return try {
        val url = getRallyImageURL(name)
        val response = imageHttpClient.get(url)
        if (response.status.value in 200..299) {
            val bytes = response.bodyAsBytes()
            if (bytes.isNotEmpty()) {
                try {
                    bytes.decodeToImageBitmap()
                    LocalDiskCache.saveBytes(key, bytes)
                    LocalDiskCache.saveTimestamp(tsKey, now)
                    return bytes
                } catch (_: Exception) {}
            }
        }
        null
    } catch (e: Exception) {
        println("Error downloading rally logo ($name): ${e.message}")
        val cached = LocalDiskCache.getBytes(key)
        if (cached != null && cached.isNotEmpty()) {
            try {
                cached.decodeToImageBitmap()
                return cached
            } catch (_: Exception) {
                LocalDiskCache.remove(key)
                null
            }
        } else null
    }
}

/** Memory cache for decoded user profile bitmaps. */
object ProfileImageMemoryCache {
    private val cache = MutableStateFlow<Map<String, ImageBitmap>>(emptyMap())

    fun get(userId: String): ImageBitmap? {
        if (userId.isBlank()) return null
        return cache.value[userId]
    }

    fun put(userId: String, bitmap: ImageBitmap) {
        if (userId.isNotBlank()) {
            cache.update { it + (userId to bitmap) }
        }
    }

    fun remove(userId: String) {
        if (userId.isNotBlank()) {
            cache.update { it - userId }
        }
    }
}

/** Memory cache for decoded rally logo bitmaps. */
object RallyLogoMemoryCache {
    private val cache = MutableStateFlow<Map<String, ImageBitmap>>(emptyMap())

    fun get(name: String): ImageBitmap? {
        if (name.isBlank()) return null
        return cache.value[name]
    }

    fun put(name: String, bitmap: ImageBitmap) {
        if (name.isNotBlank()) {
            cache.update { it + (name to bitmap) }
        }
    }
}

/**
 * Downloads and caches profile image bitmap with a 24-hour TTL.
 */
suspend fun getCachedProfileImageBitmap(userId: String): ImageBitmap? {
    if (userId.isBlank()) return null
    val upperId = userId.uppercase()
    ProfileImageMemoryCache.get(upperId)?.let { return it }

    val key = "profile_$upperId.jpg"
    val tsKey = "ts_profile_$upperId"
    val now = Clock.System.now().toEpochMilliseconds()
    val oneDayMs = 24 * 60 * 60 * 1000L
    val lastTs = LocalDiskCache.getTimestamp(tsKey)

    if (lastTs != null && (now - lastTs < oneDayMs)) {
        val cached = LocalDiskCache.getBytes(key)
        if (cached != null && cached.isNotEmpty()) {
            try {
                val bitmap = cached.decodeToImageBitmap()
                ProfileImageMemoryCache.put(upperId, bitmap)
                return bitmap
            } catch (_: Exception) {
                LocalDiskCache.remove(key)
            }
        }
    }

    val url = getProfileImageURL(upperId) ?: return null
    return try {
        val response = imageHttpClient.get(url)
        if (response.status.value in 200..299) {
            val bytes = response.bodyAsBytes()
            if (bytes.isNotEmpty()) {
                try {
                    val bitmap = bytes.decodeToImageBitmap()
                    LocalDiskCache.saveBytes(key, bytes)
                    LocalDiskCache.saveTimestamp(tsKey, now)
                    ProfileImageMemoryCache.put(upperId, bitmap)
                    return bitmap
                } catch (_: Exception) {}
            }
        } else {
            println("Profile image download returned HTTP ${response.status.value} for user $upperId")
        }
        null
    } catch (e: Exception) {
        println("Error downloading profile image ($upperId): ${e.message}")
        val cached = LocalDiskCache.getBytes(key)
        if (cached != null && cached.isNotEmpty()) {
            runCatching { cached.decodeToImageBitmap() }.getOrNull()
        } else null
    }
}

/**
 * Downloads profile image raw byte array with local disk caching (24-hour TTL).
 */
@Suppress("UNUSED")
suspend fun getCachedProfileImageData(userId: String): ByteArray? {
    if (userId.isBlank()) return null
    val upperId = userId.uppercase()
    val key = "profile_$upperId.jpg"
    val tsKey = "ts_profile_$upperId"
    val now = Clock.System.now().toEpochMilliseconds()
    val oneDayMs = 24 * 60 * 60 * 1000L
    val lastTs = LocalDiskCache.getTimestamp(tsKey)

    if (lastTs != null && (now - lastTs < oneDayMs)) {
        val cached = LocalDiskCache.getBytes(key)
        if (cached != null && cached.isNotEmpty()) {
            try {
                cached.decodeToImageBitmap()
                return cached
            } catch (_: Exception) {
                LocalDiskCache.remove(key)
            }
        }
    }

    val url = getProfileImageURL(upperId) ?: return null
    return try {
        val response = imageHttpClient.get(url)
        if (response.status.value in 200..299) {
            val bytes = response.bodyAsBytes()
            if (bytes.isNotEmpty()) {
                try {
                    bytes.decodeToImageBitmap()
                    LocalDiskCache.saveBytes(key, bytes)
                    LocalDiskCache.saveTimestamp(tsKey, now)
                    return bytes
                } catch (_: Exception) {}
            }
        } else {
            println("Profile image download returned HTTP ${response.status.value} for user $upperId")
        }
        null
    } catch (e: Exception) {
        println("Error downloading profile image ($upperId): ${e.message}")
        null
    }
}

/**
 * Clears memory and disk cache entries for [userId]'s profile picture.
 */
@Suppress("UNUSED")
fun invalidateCachedProfileImage(userId: String) {
    if (userId.isNotBlank()) {
        val upperId = userId.uppercase()
        ProfileImageMemoryCache.remove(upperId)
        LocalDiskCache.remove("profile_$upperId.jpg")
        LocalDiskCache.remove("ts_profile_$upperId")
    }
}

/**
 * Downloads and caches ID document image bytes for admin review.
 */
suspend fun getCachedUserIDImageData(userId: String, isAdmin: Boolean): ByteArray? {
    if (!isAdmin || userId.isBlank()) return null
    val upperId = userId.uppercase()
    val key = "id_$upperId.png"
    val cached = LocalDiskCache.getBytes(key)
    if (cached != null && cached.isNotEmpty()) {
        return cached
    }

    val downloaded = fetchUserIDImageData(upperId)
    if (downloaded != null && downloaded.isNotEmpty()) {
        LocalDiskCache.saveBytes(key, downloaded)
    }
    return downloaded
}

/**
 * Fetches exact rally attendee count using a `HEAD` count query instead of downloading all rows.
 */
suspend fun fetchRallyAttendeeCount(rallyId: String): Int {
    return try {
        val result = supabase.from("rally_participants")
            .select(Columns.raw("user_id")) {
                filter { eq("rally_id", rallyId) }
                count(Count.EXACT)
                limit(0)
            }
        result.countOrNull()?.toInt() ?: 0
    } catch (e: Exception) {
        println("Error counting rally attendees: ${e.message}")
        0
    }
}

/**
 * Fetches rally IDs for which [userId] has a pending join request.
 */
suspend fun fetchPendingRallyRequestIds(userId: String): Set<String> {
    if (userId.isBlank() || userId == PersonInfo.TEST_USER_ID) return emptySet()
    return try {
        supabase.from("rally_requests")
            .select {
                filter { eq("user_id", userId) }
            }
            .decodeList<RallyRequestRow>()
            .map { it.rallyId }
            .toSet()
    } catch (e: Exception) {
        println("Error fetching pending rally requests: ${e.message}")
        emptySet()
    }
}

// MARK: - UGC Moderation (Block & Report)

suspend fun fetchBlockedUserIds(userId: String): Set<String> {
    if (userId.isBlank() || userId == PersonInfo.TEST_USER_ID) return emptySet()
    return try {
        supabase.from("blocked_users")
            .select {
                filter { eq("blocker_id", userId) }
            }
            .decodeList<BlockedUserRow>()
            .map { it.blockedId }
            .toSet()
    } catch (e: Exception) {
        println("Error fetching blocked users: ${e.message}")
        emptySet()
    }
}

suspend fun fetchBlockedProfiles(userId: String): List<PersonInfo> {
    val ids = fetchBlockedUserIds(userId).toList()
    if (ids.isEmpty()) return emptyList()
    return try {
        supabase.from("profiles")
            .select {
                filter { isIn("id", ids) }
            }
            .decodeList<SupabasePersonRow>()
            .map { it.toPersonInfo() }
    } catch (e: Exception) {
        println("Error fetching blocked profiles: ${e.message}")
        emptyList()
    }
}

suspend fun blockUser(blockerId: String, blockedId: String): Result<Unit> {
    if (blockerId.isBlank() || blockedId.isBlank() || blockerId == PersonInfo.TEST_USER_ID) {
        return Result.failure(IllegalStateException("Cannot block user."))
    }
    return try {
        supabase.from("blocked_users").upsert(
            BlockedUserInsertRow(blockerId = blockerId, blockedId = blockedId)
        )
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error blocking user: ${e.message}")
        Result.failure(e)
    }
}

suspend fun unblockUser(blockerId: String, blockedId: String): Result<Unit> {
    if (blockerId.isBlank() || blockedId.isBlank() || blockerId == PersonInfo.TEST_USER_ID) {
        return Result.failure(IllegalStateException("Cannot unblock user."))
    }
    return try {
        supabase.from("blocked_users").delete {
            filter {
                eq("blocker_id", blockerId)
                eq("blocked_id", blockedId)
            }
        }
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error unblocking user: ${e.message}")
        Result.failure(e)
    }
}

suspend fun submitReport(report: ReportInsertRow): Result<Unit> {
    if (report.reporterId == PersonInfo.TEST_USER_ID) {
        return Result.failure(IllegalStateException("Test user cannot submit reports."))
    }
    return try {
        supabase.from("reports").insert(report)
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error submitting report: ${e.message}")
        Result.failure(e)
    }
}

suspend fun fetchPendingReports(): List<ReportRow> {
    return try {
        supabase.from("reports")
            .select {
                filter { eq("status", "pending") }
            }
            .decodeList<ReportRow>()
            .sortedByDescending { it.createdAt ?: "" }
    } catch (e: Exception) {
        println("Error fetching pending reports: ${e.message}")
        emptyList()
    }
}

suspend fun resolveReport(reportId: String, status: String, reviewerId: String): Result<Unit> {
    return try {
        supabase.from("reports").update(
            mapOf(
                "status" to status,
                "reviewed_by" to reviewerId,
                "resolved_at" to Clock.System.now().toString()
            )
        ) {
            filter { eq("id", reportId) }
        }
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error resolving report: ${e.message}")
        Result.failure(e)
    }
}

suspend fun adminDeleteMessage(messageId: String): Result<Unit> {
    return try {
        runCatching {
            supabase.from("read_receipts").delete {
                filter { eq("message_id", messageId) }
            }
        }
        supabase.from("messages").delete {
            filter { eq("id", messageId) }
        }
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error deleting message: ${e.message}")
        Result.failure(e)
    }
}

suspend fun adminSetUserPrivilege(targetUserId: String, privilegeLevel: String): Result<Unit> {
    return try {
        supabase.from("profiles").update(
            mapOf("privilege_level" to privilegeLevel)
        ) {
            filter { eq("id", targetUserId) }
        }
        Result.success(Unit)
    } catch (e: Exception) {
        println("Error updating privilege level: ${e.message}")
        Result.failure(e)
    }
}

/**
 * AI summary function response structure.
 */
@Serializable
data class AISummaryResponse(
    val summary: String? = null,
    val error: String? = null
)

/**
 * Invokes Supabase Edge Function `ai-summarization` to retrieve AI-generated rally summaries.
 */
suspend fun fetchAISummary(): String {
    val session = supabase.auth.currentSessionOrNull() ?: throw IllegalStateException("Not logged in")
    val accessToken = session.accessToken

    val client = HttpClient()
    return try {
        val response: HttpResponse = client.post("https://api-nas-rally.mayflower-paradise.us/functions/v1/ai-summarization") {
            header(HttpHeaders.Authorization, "Bearer $accessToken")
            header(HttpHeaders.ContentType, "application/json")
        }
        val text = response.bodyAsText()
        if (response.status.value == 200) {
            val parsed = Json.decodeFromString<AISummaryResponse>(text)
            parsed.summary ?: throw IllegalStateException("No summary returned")
        } else {
            val parsed = runCatching { Json.decodeFromString<AISummaryResponse>(text) }.getOrNull()
            throw IllegalStateException(parsed?.error ?: "Server error: ${response.status.value}")
        }
    } finally {
        client.close()
    }
}

