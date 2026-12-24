import Foundation
import SwiftUI

extension Color {
    init(hexString: String) {
        let hex = hexString.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension PersonInfo {
    var themeColor: Color {
        switch theme {
        case "Blue":
            return Color(hexString: "#1E54B3")
        case "Red":
            return Color(hexString: "#C11326")
        default:
            return Color.blue
        }
    }
}

/// Model representing user profile data in native Swift codebase.
struct PersonInfo: Identifiable {
    var id: UUID
    var name: String
    var theme: String
    var bio: String
    var ralliesJoined: Int = 0
    var rallieNames: [String] = []
    var privligeLevel: String
    var tos: Bool
    var instaHandle: String
    var carModel: String
    var phoneNumber: String
    var aiSummariesEnabled: Bool = true

    var toAdminProfile: AdminProfile {
        AdminProfile(
            id: id,
            name: name,
            bio: bio,
            privligeLevel: privligeLevel,
            theme: theme,
            tos: tos,
            instaHandle: instaHandle,
            carModel: carModel,
            phoneNumber: phoneNumber
        )
    }
}

extension PersonInfo {
    static let testUserID = UUID(uuid: (0x54, 0x45, 0x53, 0x54, 0x55, 0x53, 0x45, 0x52, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01))

    static var testUser: PersonInfo {
        PersonInfo(
            id: testUserID,
            name: "Test User",
            theme: "Auto",
            bio: "Local development profile",
            ralliesJoined: 0,
            rallieNames: [],
            privligeLevel: "User",
            tos: true,
            instaHandle: "",
            carModel: "",
            phoneNumber: "",
            aiSummariesEnabled: true
        )
    }

    var isTestUser: Bool {
        id == Self.testUserID
    }
}

struct CalendarEvent {
    var eventName: String
    var eventDate: String
    var eventTime: String
    var eventLocation: String
    var eventDescription: String
    var eventImage: String
    var peopleGoing: Int
}

struct Message: Codable, Identifiable, Equatable {
    let id: UUID
    let groupId: UUID
    let senderId: UUID
    let content: String
    let createdAt: Date
    
    enum CodingKeys: String, CodingKey {
        case id, content
        case groupId = "group_id"
        case senderId = "sender_id"
        case createdAt = "created_at"
    }
}

struct ReadReceipt: Codable, Identifiable, Equatable {
    var id: String { "\(messageId.uuidString)_\(userId.uuidString)" }
    let messageId: UUID
    let userId: UUID
    let readAt: Date
    
    enum CodingKeys: String, CodingKey {
        case messageId = "message_id"
        case userId = "user_id"
        case readAt = "read_at"
    }
}

struct GroupMemberRow: Codable {
    let groupId: UUID
    let userId: UUID
    
    enum CodingKeys: String, CodingKey {
        case groupId = "group_id"
        case userId = "user_id"
    }
}

struct RallyRow: Codable, Identifiable {
    let id: UUID
    let name: String
    let description: String?
    let eventStart: String?
    let eventEnd: String?
    let eventImage: String?
    let eventCost: Double?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case description
        case eventStart = "event_start"
        case eventEnd = "event_end"
        case eventImage = "event_image"
        case eventCost = "event_cost"
    }
}

struct BlockedUserRow: Codable, Identifiable {
    let id: UUID
    let blockerId: UUID
    let blockedId: UUID
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case blockerId = "blocker_id"
        case blockedId = "blocked_id"
        case createdAt = "created_at"
    }
}

struct BlockedUserInsertRow: Encodable {
    let blocker_id: UUID
    let blocked_id: UUID
}

enum ReportReason: String, CaseIterable, Identifiable {
    case harassment = "Harassment or Abuse"
    case hateSpeech = "Hate Speech or Discrimination"
    case inappropriateContent = "Inappropriate or Explicit Content"
    case spam = "Spam or Scam"
    case other = "Other"

    var id: String { rawValue }
}

struct ReportInsertRow: Encodable {
    let reporter_id: UUID
    let reported_user_id: UUID
    let message_id: UUID?
    let group_id: UUID?
    let message_excerpt: String?
    let reason: String
    let details: String?
}

struct ReportRow: Codable, Identifiable {
    let id: UUID
    let reporterId: UUID?
    let reportedUserId: UUID
    let messageId: UUID?
    let groupId: UUID?
    let messageExcerpt: String?
    let reason: String
    let details: String?
    let status: String
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case reporterId = "reporter_id"
        case reportedUserId = "reported_user_id"
        case messageId = "message_id"
        case groupId = "group_id"
        case messageExcerpt = "message_excerpt"
        case reason
        case details
        case status
        case createdAt = "created_at"
    }
}
