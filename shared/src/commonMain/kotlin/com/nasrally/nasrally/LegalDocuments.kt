package com.nasrally.nasrally

import io.ktor.client.HttpClient
import io.ktor.client.request.get
import io.ktor.client.statement.bodyAsText
import io.ktor.http.isSuccess
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

/**
 * Type of legal policy document hosted in the public read-only Supabase `legal` storage bucket.
 */
enum class LegalDocumentType(
    val displayTitle: String,
    val fileName: String,
    val url: String,
    val contentCacheKey: String,
    val acceptedHashPrefix: String
) {
    TERMS_OF_SERVICE(
        displayTitle = "Terms of Service",
        fileName = "terms_of_service.md",
        url = LegalLinks.TERMS_OF_SERVICE_MD_URL,
        contentCacheKey = "legal_doc_terms_md",
        acceptedHashPrefix = "legal_accepted_terms_hash_"
    ),
    PRIVACY_POLICY(
        displayTitle = "Privacy Policy",
        fileName = "privacy-policy.md",
        url = LegalLinks.PRIVACY_POLICY_MD_URL,
        contentCacheKey = "legal_doc_privacy_md",
        acceptedHashPrefix = "legal_accepted_privacy_hash_"
    )
}

/**
 * Represents a fetched legal document and its deterministic content hash for update detection.
 */
data class LegalDocument(
    val type: LegalDocumentType,
    val markdown: String,
    val versionHash: String,
    val isFromRemote: Boolean
)

/**
 * Represents one or more legal policies that were updated after the user last accepted them.
 */
data class PendingLegalUpdates(
    val tosDocument: LegalDocument? = null,
    val privacyDocument: LegalDocument? = null
) {
    val hasUpdates: Boolean get() = tosDocument != null || privacyDocument != null

    val summaryLabel: String
        get() = when {
            tosDocument != null && privacyDocument != null ->
                "Terms of Service and Privacy Policy have been updated"
            tosDocument != null ->
                "Terms of Service has been updated"
            privacyDocument != null ->
                "Privacy Policy has been updated"
            else -> ""
        }
}

/**
 * Fetches legal markdown documents from the public read-only Supabase `legal` bucket,
 * caches them locally for offline viewing, and tracks accepted content hashes per user
 * to drive the in-app policy update banner system.
 */
object LegalDocumentsManager {
    private val httpClient = HttpClient()

    private val _pendingUpdates = MutableStateFlow<PendingLegalUpdates?>(null)
    val pendingUpdates: StateFlow<PendingLegalUpdates?> = _pendingUpdates.asStateFlow()

    val defaultTermsMarkdown: String = """
        # Terms of Service for NAS Rally

        Welcome to the NAS-Rally App. By using this application, you confirm that you are at least 16 years old and agree to comply with these Terms of Service and our Privacy Policy. If you do not agree to these terms, please do not use the app.

        ## 1. Zero-Tolerance Code of Conduct & UGC Policy
        NAS Rally maintains zero tolerance for objectionable content or abusive users. Harassment, hate speech, threats, discrimination, sexually explicit content, spam, or abusive behavior in chats or profiles will not be tolerated. Users can report offending messages or users and block abusive users immediately in-app. Administrators may remove content and suspend or terminate violating accounts without prior notice. Report abuse directly to ${LegalLinks.SUPPORT_EMAIL}.

        **Respect the Road:** Users must treat all roads, trails, and physical environments with respect. Do not engage in activities that cause unnecessary damage to public or private property, local infrastructure, or the natural environment.

        ## 2. Compliance with Laws and Regulations
        - **Follow the Law:** You agree to strictly adhere to all applicable local, state, and federal laws, regulations, and ordinances.
        - **Traffic and Safety Rules:** You are solely responsible for obeying all traffic laws, speed limits, and road signs. The NAS-Rally App is not an excuse to drive recklessly, unlawfully, or dangerously.

        ## 3. Assumption of Risk and Liability
        - **Personal Responsibility:** You assume all risks associated with your use of the app and your actions on the road.
        - **Disclaimer:** The developers, administrators, and affiliates of the NAS-Rally App are not liable for any property damage, personal injury, traffic violations, legal consequences, or loss of life that may occur while using the app or participating in related events.

        ## 4. Account Termination
        Administrators reserve the right to suspend or terminate any user account at any time, without prior notice, if a user violates these Terms of Service, acts dangerously on the road, or creates a toxic environment for other members.

        ## 5. Modifications to Terms
        We reserve the right to update or modify these Terms of Service at any time. Continued use of the NAS-Rally App constitutes your acceptance of the revised terms.
    """.trimIndent()

    val defaultPrivacyMarkdown: String = """
        # Privacy Policy for NAS Rally

        Reign Rally LLC collects account information, profile details, optional government-issued ID verification images, rally participation records, digital waiver signatures, group chat messages, and push notification tokens strictly to operate and secure the NAS Rally Service.

        For the full Privacy Policy, visit ${LegalLinks.PRIVACY_POLICY_URL} or contact ${LegalLinks.SUPPORT_EMAIL}.
    """.trimIndent()

    /**
     * Computes a deterministic FNV-1a 64-bit hex fingerprint over normalized line endings
     * so formatting whitespace differences do not trigger false update banners.
     */
    fun computeVersionHash(content: String): String {
        val normalized = content.replace("\r\n", "\n").trim()
        var hash = -3750763034362895579L // 0xcbf29ce484222325
        val prime = 1099511628211L       // 0x100000001b3
        for (ch in normalized) {
            hash = hash xor ch.code.toLong()
            hash *= prime
        }
        return hash.toULong().toString(16).padStart(16, '0')
    }

    private fun fallbackMarkdown(type: LegalDocumentType): String = when (type) {
        LegalDocumentType.TERMS_OF_SERVICE -> defaultTermsMarkdown
        LegalDocumentType.PRIVACY_POLICY -> defaultPrivacyMarkdown
    }

    /**
     * Fetches a legal markdown document from the public `legal` storage bucket,
     * falling back to the cached copy and then bundled default copy if unavailable.
     */
    suspend fun fetchDocument(type: LegalDocumentType): LegalDocument {
        try {
            val response = httpClient.get(type.url)
            if (response.status.isSuccess()) {
                val text = response.bodyAsText().trim()
                if (text.isNotEmpty()) {
                    LocalCache.setString(type.contentCacheKey, text)
                    return LegalDocument(
                        type = type,
                        markdown = text,
                        versionHash = computeVersionHash(text),
                        isFromRemote = true
                    )
                }
            }
        } catch (e: Exception) {
            println("Failed to fetch ${type.fileName} from legal bucket: ${e.message}")
        }

        val cached = LocalCache.getString(type.contentCacheKey)?.trim()
        val resolved = if (!cached.isNullOrEmpty()) cached else fallbackMarkdown(type)
        return LegalDocument(
            type = type,
            markdown = resolved,
            versionHash = computeVersionHash(resolved),
            isFromRemote = false
        )
    }

    /**
     * Checks both Terms of Service and Privacy Policy against the user's last accepted hashes.
     *
     * On first launch after upgrading (when [userHasAcceptedExistingTos] is `true` and no hash
     * is stored yet), the current remote hash is recorded as baseline so existing users are only
     * prompted when a policy actually changes.
     */
    suspend fun checkForUpdates(userId: String, userHasAcceptedExistingTos: Boolean): PendingLegalUpdates {
        val tosDoc = fetchDocument(LegalDocumentType.TERMS_OF_SERVICE)
        val privacyDoc = fetchDocument(LegalDocumentType.PRIVACY_POLICY)

        val tosKey = "${LegalDocumentType.TERMS_OF_SERVICE.acceptedHashPrefix}$userId"
        val privacyKey = "${LegalDocumentType.PRIVACY_POLICY.acceptedHashPrefix}$userId"

        val acceptedTosHash = LocalCache.getString(tosKey)
        val acceptedPrivacyHash = LocalCache.getString(privacyKey)

        var pendingTos: LegalDocument? = null
        var pendingPrivacy: LegalDocument? = null

        if (tosDoc.isFromRemote) {
            if (acceptedTosHash == null) {
                if (userHasAcceptedExistingTos) {
                    LocalCache.setString(tosKey, tosDoc.versionHash)
                } else {
                    pendingTos = tosDoc
                }
            } else if (acceptedTosHash != tosDoc.versionHash) {
                pendingTos = tosDoc
            }
        }

        if (privacyDoc.isFromRemote) {
            if (acceptedPrivacyHash == null) {
                if (userHasAcceptedExistingTos) {
                    LocalCache.setString(privacyKey, privacyDoc.versionHash)
                } else {
                    pendingPrivacy = privacyDoc
                }
            } else if (acceptedPrivacyHash != privacyDoc.versionHash) {
                pendingPrivacy = privacyDoc
            }
        }

        val result = PendingLegalUpdates(tosDocument = pendingTos, privacyDocument = pendingPrivacy)
        _pendingUpdates.value = if (result.hasUpdates) result else null
        return result
    }

    /**
     * Marks a single legal document version hash as accepted by [userId].
     */
    fun acceptDocument(userId: String, document: LegalDocument) {
        LocalCache.setString("${document.type.acceptedHashPrefix}$userId", document.versionHash)
        val current = _pendingUpdates.value ?: return
        val updated = when (document.type) {
            LegalDocumentType.TERMS_OF_SERVICE -> current.copy(tosDocument = null)
            LegalDocumentType.PRIVACY_POLICY -> current.copy(privacyDocument = null)
        }
        _pendingUpdates.value = if (updated.hasUpdates) updated else null
    }

    /**
     * Marks all currently provided legal documents as accepted by [userId].
     */
    fun acceptAll(userId: String, tosDocument: LegalDocument?, privacyDocument: LegalDocument?) {
        tosDocument?.let {
            LocalCache.setString("${LegalDocumentType.TERMS_OF_SERVICE.acceptedHashPrefix}$userId", it.versionHash)
        }
        privacyDocument?.let {
            LocalCache.setString("${LegalDocumentType.PRIVACY_POLICY.acceptedHashPrefix}$userId", it.versionHash)
        }
        _pendingUpdates.value = null
    }

    /**
     * Converts basic Markdown formatting into clean, readable plain text for Compose text views.
     */
    fun formatMarkdownForDisplay(markdown: String): String {
        return markdown
            .replace("\r\n", "\n")
            .lines()
            .joinToString("\n") { line ->
                val trimmed = line.trimStart()
                when {
                    trimmed == "---" || trimmed == "***" -> ""
                    trimmed.startsWith("### ") -> trimmed.removePrefix("### ").trim()
                    trimmed.startsWith("## ") -> "\n${trimmed.removePrefix("## ").trim()}"
                    trimmed.startsWith("# ") -> trimmed.removePrefix("# ").trim()
                    trimmed.startsWith("- ") -> "• ${trimmed.removePrefix("- ").trim()}"
                    trimmed.startsWith("* ") -> "• ${trimmed.removePrefix("* ").trim()}"
                    else -> line
                }
                    .replace(Regex("\\[([^\\]]+)]\\(([^)]+)\\)"), "$1 ($2)")
                    .replace("**", "")
            }
            .replace(Regex("\n{3,}"), "\n\n")
            .trim()
    }

    fun clearPendingUpdates() {
        _pendingUpdates.value = null
    }
}
