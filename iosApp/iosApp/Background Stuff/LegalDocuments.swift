//
//  LegalDocuments.swift
//  NAS Rally
//

import Foundation
import Combine

/// Legal markdown documents hosted in the public read-only Supabase `legal` storage bucket.
enum LegalDocumentType: String, CaseIterable, Identifiable {
    case termsOfService = "terms"
    case privacyPolicy = "privacy"

    var id: String { rawValue }

    var displayTitle: String {
        switch self {
        case .termsOfService: return "Terms of Service"
        case .privacyPolicy: return "Privacy Policy"
        }
    }

    var fileName: String {
        switch self {
        case .termsOfService: return "terms_of_service.md"
        case .privacyPolicy: return "privacy-policy.md"
        }
    }

    var url: URL {
        switch self {
        case .termsOfService: return LegalLinks.termsOfServiceMarkdownURL
        case .privacyPolicy: return LegalLinks.privacyPolicyMarkdownURL
        }
    }

    var contentCacheKey: String {
        switch self {
        case .termsOfService: return "legal_doc_terms_md"
        case .privacyPolicy: return "legal_doc_privacy_md"
        }
    }

    func acceptedHashKey(for userId: UUID) -> String {
        "legal_accepted_\(rawValue)_hash_\(userId.uuidString.uppercased())"
    }
}

struct LegalDocument: Identifiable {
    var id: String { type.rawValue }
    let type: LegalDocumentType
    let markdown: String
    let versionHash: String
    let isFromRemote: Bool
}

struct PendingLegalUpdates {
    var tosDocument: LegalDocument?
    var privacyDocument: LegalDocument?

    var hasUpdates: Bool {
        tosDocument != nil || privacyDocument != nil
    }

    var summaryLabel: String {
        switch (tosDocument != nil, privacyDocument != nil) {
        case (true, true):
            return "Terms of Service and Privacy Policy have been updated"
        case (true, false):
            return "Terms of Service has been updated"
        case (false, true):
            return "Privacy Policy has been updated"
        default:
            return ""
        }
    }
}

@MainActor
final class LegalDocumentsManager: ObservableObject {
    static let shared = LegalDocumentsManager()

    @Published var pendingUpdates: PendingLegalUpdates? = nil

    private let defaults = UserDefaults.standard

    static let defaultTermsMarkdown: String = """
    # Terms of Service for NAS Rally

    Welcome to the NAS-Rally App. By using this application, you confirm that you are at least 16 years old and agree to comply with these Terms of Service and our Privacy Policy. If you do not agree to these terms, please do not use the app.

    ## 1. Zero-Tolerance Code of Conduct & UGC Policy
    NAS Rally maintains zero tolerance for objectionable content or abusive users. Harassment, hate speech, threats, discrimination, sexually explicit content, spam, or abusive behavior in chats or profiles will not be tolerated. Users can report offending messages or users and block abusive users immediately in-app. Administrators may remove content and suspend or terminate violating accounts without prior notice. Report abuse directly to \(LegalLinks.supportEmail).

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
    """

    static let defaultPrivacyMarkdown: String = """
    # Privacy Policy for NAS Rally

    Reign Rally LLC collects account information, profile details, optional government-issued ID verification images, rally participation records, digital waiver signatures, group chat messages, and push notification tokens strictly to operate and secure the NAS Rally Service.

    For the full Privacy Policy, visit \(LegalLinks.privacyPolicyURL.absoluteString) or contact \(LegalLinks.supportEmail).
    """

    private init() {}

    /// Deterministic FNV-1a 64-bit hex fingerprint matching the Kotlin implementation.
    nonisolated static func computeVersionHash(_ content: String) -> String {
        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var hash: UInt64 = 0xcbf29ce484222325
        let prime: UInt64 = 0x100000001b3
        for scalar in normalized.unicodeScalars {
            hash ^= UInt64(scalar.value)
            hash &*= prime
        }
        return String(format: "%016llx", hash)
    }

    nonisolated static func formatMarkdownForDisplay(_ markdown: String) -> String {
        let lines = markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        let formatted = lines.map { line -> String in
            let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
            var out: String
            if trimmed == "---" || trimmed == "***" {
                out = ""
            } else if trimmed.hasPrefix("### ") {
                out = String(trimmed.dropFirst(4))
            } else if trimmed.hasPrefix("## ") {
                out = "\n" + String(trimmed.dropFirst(3))
            } else if trimmed.hasPrefix("# ") {
                out = String(trimmed.dropFirst(2))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                out = "• " + String(trimmed.dropFirst(2))
            } else {
                out = line
            }
            out = out.replacingOccurrences(of: "**", with: "")
            return out
        }.joined(separator: "\n")
        return formatted
            .replacingOccurrences(of: "\n\n\n+", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func fallbackMarkdown(for type: LegalDocumentType) -> String {
        switch type {
        case .termsOfService: return Self.defaultTermsMarkdown
        case .privacyPolicy: return Self.defaultPrivacyMarkdown
        }
    }

    func fetchDocument(type: LegalDocumentType) async -> LegalDocument {
        var request = URLRequest(url: type.url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
               let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !text.isEmpty {
                defaults.set(text, forKey: type.contentCacheKey)
                return LegalDocument(
                    type: type,
                    markdown: text,
                    versionHash: Self.computeVersionHash(text),
                    isFromRemote: true
                )
            }
        } catch {
            print("Failed to fetch \(type.fileName) from legal bucket: \(error)")
        }

        let cached = defaults.string(forKey: type.contentCacheKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = (cached?.isEmpty == false) ? cached! : fallbackMarkdown(for: type)
        return LegalDocument(
            type: type,
            markdown: resolved,
            versionHash: Self.computeVersionHash(resolved),
            isFromRemote: false
        )
    }

    func checkForUpdates(userId: UUID, userHasAcceptedExistingTos: Bool) async {
        async let tosTask = fetchDocument(type: .termsOfService)
        async let privacyTask = fetchDocument(type: .privacyPolicy)
        let (tosDoc, privacyDoc) = await (tosTask, privacyTask)

        let tosKey = LegalDocumentType.termsOfService.acceptedHashKey(for: userId)
        let privacyKey = LegalDocumentType.privacyPolicy.acceptedHashKey(for: userId)

        let acceptedTosHash = defaults.string(forKey: tosKey)
        let acceptedPrivacyHash = defaults.string(forKey: privacyKey)

        var pendingTos: LegalDocument? = nil
        var pendingPrivacy: LegalDocument? = nil

        if tosDoc.isFromRemote {
            if acceptedTosHash == nil {
                if userHasAcceptedExistingTos {
                    defaults.set(tosDoc.versionHash, forKey: tosKey)
                } else {
                    pendingTos = tosDoc
                }
            } else if acceptedTosHash != tosDoc.versionHash {
                pendingTos = tosDoc
            }
        }

        if privacyDoc.isFromRemote {
            if acceptedPrivacyHash == nil {
                if userHasAcceptedExistingTos {
                    defaults.set(privacyDoc.versionHash, forKey: privacyKey)
                } else {
                    pendingPrivacy = privacyDoc
                }
            } else if acceptedPrivacyHash != privacyDoc.versionHash {
                pendingPrivacy = privacyDoc
            }
        }

        let result = PendingLegalUpdates(tosDocument: pendingTos, privacyDocument: pendingPrivacy)
        pendingUpdates = result.hasUpdates ? result : nil
    }

    func accept(userId: UUID, tosDocument: LegalDocument?, privacyDocument: LegalDocument?) {
        if let tos = tosDocument {
            defaults.set(tos.versionHash, forKey: LegalDocumentType.termsOfService.acceptedHashKey(for: userId))
        }
        if let privacy = privacyDocument {
            defaults.set(privacy.versionHash, forKey: LegalDocumentType.privacyPolicy.acceptedHashKey(for: userId))
        }
        pendingUpdates = nil
    }

    func clearPendingUpdates() {
        pendingUpdates = nil
    }
}
