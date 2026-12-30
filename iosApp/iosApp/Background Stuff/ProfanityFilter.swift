//
//  ProfanityFilter.swift
//  NAS Rally
//

import Foundation
import UIKit

enum LegalLinks {
    static let privacyPolicyURL = URL(string: "https://web-nas-rally.mayflower-paradise.us/privacy")!
    static let termsOfServiceURL = URL(string: "https://web-nas-rally.mayflower-paradise.us/terms")!
    static let accountDeletionURL = URL(string: "https://web-nas-rally.mayflower-paradise.us/delete-account")!
    static let supportEmail = "info@nasrally.com"

    /// Public read-only Supabase Storage bucket hosting `privacy-policy.md` and `terms_of_service.md`.
    static let legalBucketName = "legal"
    static let privacyPolicyMarkdownURL = URL(
        string: "https://api-nas-rally.mayflower-paradise.us/storage/v1/object/public/\(legalBucketName)/privacy-policy.md"
    )!
    static let termsOfServiceMarkdownURL = URL(
        string: "https://api-nas-rally.mayflower-paradise.us/storage/v1/object/public/\(legalBucketName)/terms_of_service.md"
    )!
}

enum ProfanityFilter {
    private static let blockedTerms: Set<String> = [
        "fuck", "fucking", "fucker", "shit", "shitty", "bitch", "cunt",
        "nigger", "nigga", "faggot", "fag", "kike", "spic", "chink",
        "wetback", "retard", "retarded", "whore", "slut", "kys"
    ]

    private static let blockedPhrases: [String] = [
        "kill yourself"
    ]

    private static func normalize(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for ch in text.lowercased() {
            switch ch {
            case "0": out.append("o")
            case "1", "!": out.append("i")
            case "3": out.append("e")
            case "4", "@": out.append("a")
            case "5", "$": out.append("s")
            case "7": out.append("t")
            default: out.append(ch)
            }
        }
        return out
    }

    static func containsObjectionableContent(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let normalized = normalize(trimmed)
        if blockedPhrases.contains(where: { normalized.contains($0) }) {
            return true
        }
        let words = normalized.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }
        return words.contains { blockedTerms.contains($0) }
    }
}

extension UIImage {
    /// Resizes image proportionally so its largest dimension is at most `maxDimension` and encodes as JPEG.
    func resizedAndCompressedJPEGData(maxDimension: CGFloat = 1600, quality: CGFloat = 0.85) -> Data? {
        let largest = max(size.width, size.height)
        let targetImage: UIImage
        if largest > maxDimension && largest > 0 {
            let scale = maxDimension / largest
            let newSize = CGSize(width: max(1, size.width * scale), height: max(1, size.height * scale))
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in
                self.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = self
        }
        return targetImage.jpegData(compressionQuality: quality)
    }
}
