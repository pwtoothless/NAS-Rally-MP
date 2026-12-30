//
//  Supabase.swift
//  NAS Rally
//

import Foundation
import Supabase

/// Global Supabase client instance configured with API URL and publishable key.
let supabase = SupabaseClient(
    supabaseURL: URL(string: "https://api-nas-rally.mayflower-paradise.us")!,
    supabaseKey: Bundle.main.object(forInfoDictionaryKey: "SERVICE_KEY") as? String ?? ""
)

// Helper struct for encoding dynamic values
struct AnyEncodable: Encodable {
    private let encode: (Encoder) throws -> Void

    init<T: Encodable>(_ value: T) {
        self.encode = { encoder in try value.encode(to: encoder) }
    }

    func encode(to encoder: Encoder) throws {
        try encode(encoder)
    }
}

// MARK: - Helper Function for Logout
func logout() async {
    try? await supabase.auth.signOut()
}

func deleteUserAccount(userId: UUID) async {
    let upperId = userId.uuidString.uppercased()

    _ = try? await supabase.storage.from("Profile Pictures").remove(paths: ["\(upperId)/images/profile.jpg"])
    _ = try? await supabase.storage.from("User-IDs").remove(paths: ["\(upperId)/userid.png"])

    do {
        try await supabase.rpc("delete_user_account", params: ["target_user_id": userId.uuidString]).execute()
    } catch {
        print("RPC delete_user_account failed: \(error), attempting fallback profile update...")
        struct ScrubRow: Encodable {
            let privilege_level: String
            let name: String
            let bio: String
            let insta_handle: String
            let car_model: String
            let phone_number: String
            let tos: Bool
        }
        _ = try? await supabase.from("profiles")
            .update(ScrubRow(
                privilege_level: "Removed",
                name: "Deleted User",
                bio: "",
                insta_handle: "",
                car_model: "",
                phone_number: "",
                tos: false
            ))
            .eq("id", value: userId.uuidString)
            .execute()
    }

    invalidateCachedProfileImage(for: userId)
    CacheManager.shared.removeData(forKey: "id_\(upperId).png")
    if let bundleId = Bundle.main.bundleIdentifier {
        UserDefaults.standard.removePersistentDomain(forName: bundleId)
    }
    try? await supabase.auth.signOut()
}

nonisolated private struct SupabasePersonRow: Codable {
    var id: UUID
    var name: String?
    var theme: String?
    var bio: String?
    var privligeLevel: String?
    var tos: Bool?
    var instaHandle: String?
    var carModel: String?
    var phoneNumber: String?
    var aiSummariesEnabled: Bool?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case theme
        case bio
        case privligeLevel = "privilege_level"
        case tos
        case instaHandle = "insta_handle"
        case carModel = "car_model"
        case phoneNumber = "phone_number"
        case aiSummariesEnabled = "ai_summaries_enabled"
    }
    
    func toPersonInfo(ralliesJoined: Int = 0, rallieNames: [String] = []) -> PersonInfo {
        PersonInfo(
            id: id,
            name: name ?? "",
            theme: theme ?? "Auto",
            bio: bio ?? "",
            ralliesJoined: ralliesJoined,
            rallieNames: rallieNames,
            privligeLevel: privligeLevel ?? "User",
            tos: tos ?? false,
            instaHandle: instaHandle ?? "",
            carModel: carModel ?? "",
            phoneNumber: phoneNumber ?? "",
            aiSummariesEnabled: aiSummariesEnabled ?? true
        )
    }
}

// MARK: - App Helper Functions
func fetchCurrentProfile() async throws -> PersonInfo? {
    let session = try await supabase.auth.session
    return try await loadPersonInfo(for: session.user.id)
}

nonisolated private struct NewSupabasePersonRow: Encodable {
    var id: UUID
    var name: String
    var theme: String
    var bio: String
    var privligeLevel: String
    var tos: Bool
    var instaHandle: String? = nil
    var carModel: String? = nil
    var phoneNumber: String? = nil
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case theme
        case bio
        case privligeLevel = "privilege_level"
        case tos
        case instaHandle = "insta_handle"
        case carModel = "car_model"
        case phoneNumber = "phone_number"
    }
}

nonisolated private struct SupabaseProfileUpdateRow: Encodable {
    var name: String
    var bio: String
    var instaHandle: String
    var carModel: String
    var phoneNumber: String

    enum CodingKeys: String, CodingKey {
        case name
        case bio
        case instaHandle = "insta_handle"
        case carModel = "car_model"
        case phoneNumber = "phone_number"
    }
}

struct SupabaseThemeUpdateRow: Encodable {
    let theme: String
}

func updateTheme(personID: UUID, theme: String) async {
    do {
        try await supabase.from("profiles")
            .update(SupabaseThemeUpdateRow(theme: theme))
            .eq("id", value: personID.uuidString)
            .execute()
    } catch {
        print("Error updating theme: \(error)")
    }
}

struct SupabaseTOSUpdateRow: Encodable {
    let tos: Bool
}

func updateTOS(personID: UUID, tos: Bool) async {
    do {
        try await supabase.from("profiles")
            .update(SupabaseTOSUpdateRow(tos: tos))
            .eq("id", value: personID.uuidString)
            .execute()
    } catch {
        print("Error updating TOS: \(error)")
    }
}

enum AuthResult {
    case success(PersonInfo)
    case failure(String)
}

func login(Email: String, Password: String) async -> AuthResult {
    do {
        let session = try await supabase.auth.signIn(email: Email.trimmingCharacters(in: .whitespacesAndNewlines), password: Password)
        let nameMeta = session.user.userMetadata["name"]?.value as? String ?? Email.trimmingCharacters(in: .whitespacesAndNewlines)
        let personInfo = try await loadPersonInfoOrCreateDefault(
            userID: session.user.id,
            name: nameMeta
        )
        if personInfo.privligeLevel == "Removed" || personInfo.privligeLevel == "Suspended" {
            try? await supabase.auth.signOut()
            return .failure("This account has been suspended or removed. Contact \(LegalLinks.supportEmail) for assistance.")
        }
        return .success(personInfo)
    } catch {
        print("Login failed: \(error)")
        return .failure(authErrorMessage(for: error, fallback: "Login failed. Please check your credentials."))
    }
}

func signup(Name: String, Email: String, Password: String) async -> AuthResult {
    if ProfanityFilter.containsObjectionableContent(Name) {
        return .failure("Display name contains objectionable content.")
    }
    do {
        let cleanName = Name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanEmail = Email.trimmingCharacters(in: .whitespacesAndNewlines)
        let authResponse = try await supabase.auth.signUp(
            email: cleanEmail,
            password: Password,
            data: ["name": AnyJSON.string(cleanName)]
        )

        guard authResponse.session != nil else {
            return .failure("Account created. Please check your email to confirm your account before logging in.")
        }

        let newPerson = NewSupabasePersonRow(
            id: authResponse.user.id,
            name: cleanName,
            theme: "Auto",
            bio: "",
            privligeLevel: "User",
            tos: false
        )
        
        try await supabase.from("profiles")
            .upsert(newPerson, onConflict: "id")
            .execute()
        
        let personInfo = try await loadPersonInfo(for: authResponse.user.id)
        return .success(personInfo)
    } catch {
        print("Signup failed: \(error)")
        return .failure(authErrorMessage(for: error, fallback: "Signup failed. Please try again."))
    }
}

private func loadPersonInfo(for userID: UUID) async throws -> PersonInfo {
    let personRow: SupabasePersonRow = try await supabase.from("profiles")
        .select()
        .eq("id", value: userID.uuidString)
        .single()
        .execute()
        .value
    
    struct ParticipantRow: Codable {
        let rally_id: UUID
    }
    
    let participantRows: [ParticipantRow] = (try? await supabase.from("rally_participants")
        .select("rally_id")
        .eq("user_id", value: userID.uuidString)
        .execute()
        .value) ?? []
    
    let rallyIDs = participantRows.map { $0.rally_id }
    
    var rallieNames: [String] = []
    if !rallyIDs.isEmpty {
        struct RallyNameRow: Codable {
            let id: UUID
            let name: String
        }
        let rallyIDStrings = rallyIDs.map { $0.uuidString }
        let rallyRows: [RallyNameRow] = (try? await supabase.from("rallies")
            .select("id, name")
            .in("id", values: rallyIDStrings)
            .execute()
            .value) ?? []
        rallieNames = rallyRows.map { $0.name }
    }
    
    return personRow.toPersonInfo(ralliesJoined: rallieNames.count, rallieNames: rallieNames)
}

private func loadPersonInfoOrCreateDefault(userID: UUID, name: String) async throws -> PersonInfo {
    do {
        return try await loadPersonInfo(for: userID)
    } catch let error as PostgrestError where error.code == "PGRST116" {
        let newPerson = NewSupabasePersonRow(
            id: userID,
            name: name,
            theme: "Auto",
            bio: "",
            privligeLevel: "User",
            tos: false
        )
        
        try await supabase.from("profiles")
            .upsert(newPerson, onConflict: "id")
            .execute()
        
        return try await loadPersonInfo(for: userID)
    }
}

private func authErrorMessage(for error: any Error, fallback: String) -> String {
    if let urlError = error as? URLError {
        switch urlError.code {
        case .cannotConnectToHost, .cannotFindHost, .networkConnectionLost, .notConnectedToInternet, .timedOut:
            return "Could not connect to the server. Check the network or Supabase server."
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
            return "Could not establish a secure connection to the server. Check the HTTPS certificate and proxy configuration."
        default:
            return urlError.localizedDescription
        }
    }
    
    if let authError = error as? AuthError {
        return authError.localizedDescription
    }
    
    return error.localizedDescription.isEmpty ? fallback : error.localizedDescription
}

func updateProfile(person: PersonInfo) async throws {
    if ProfanityFilter.containsObjectionableContent(person.name) ||
        ProfanityFilter.containsObjectionableContent(person.bio) ||
        ProfanityFilter.containsObjectionableContent(person.instaHandle) ||
        ProfanityFilter.containsObjectionableContent(person.carModel) {
        throw NSError(
            domain: "ProfanityFilter",
            code: 400,
            userInfo: [NSLocalizedDescriptionKey: "Profile text contains objectionable content and cannot be saved."]
        )
    }

    let updateData = SupabaseProfileUpdateRow(
        name: person.name,
        bio: person.bio,
        instaHandle: person.instaHandle,
        carModel: person.carModel,
        phoneNumber: person.phoneNumber
    )
    
    try await supabase.from("profiles")
        .update(updateData)
        .eq("id", value: person.id.uuidString)
        .execute()
}

func updateAISummariesEnabled(personID: UUID, enabled: Bool) async {
    struct AISummaryToggleRow: Encodable {
        let ai_summaries_enabled: Bool
    }
    _ = try? await supabase.from("profiles")
        .update(AISummaryToggleRow(ai_summaries_enabled: enabled))
        .eq("id", value: personID.uuidString)
        .execute()
}

func uploadProfileImage(for userID: UUID, data: Data) async throws {
    let path = "\(userID.uuidString.uppercased())/images/profile.jpg"
    try await supabase.storage
        .from("Profile Pictures")
        .upload(
            path,
            data: data,
            options: FileOptions(contentType: "image/jpeg", upsert: true)
        )
    invalidateCachedProfileImage(for: userID)
}

func changePassword(newPassword: String) async -> String? {
    do {
        try await supabase.auth.update(user: UserAttributes(password: newPassword))
        return nil
    } catch {
        return authErrorMessage(for: error, fallback: "Failed to update password.")
    }
}

func adminResetUserPassword(targetUserId: UUID) async -> Result<String, Error> {
    do {
        let session = try await supabase.auth.session
        guard let url = URL(string: "https://api-nas-rally.mayflower-paradise.us/functions/v1/admin-reset-password") else {
            return .failure(URLError(.badURL))
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(session.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(["target_user_id": targetUserId.uuidString])

        let (data, response) = try await URLSession.shared.data(for: request)
        struct ResetResp: Decodable {
            let temporary_password: String?
            let error: String?
        }
        let parsed = try? JSONDecoder().decode(ResetResp.self, from: data)
        if let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
           let tempPw = parsed?.temporary_password {
            return .success(tempPw)
        }
        let msg = parsed?.error ?? "Failed to reset user password."
        return .failure(NSError(domain: "AdminReset", code: 1, userInfo: [NSLocalizedDescriptionKey: msg]))
    } catch {
        return .failure(error)
    }
}

func getProfileImageURL(for userID: UUID) throws -> URL {
    return try supabase.storage
        .from("Profile Pictures")
        .getPublicURL(path: userID.uuidString.uppercased() + "/images/profile.jpg")
}

func fetchUserIDImageData(for userID: UUID) async throws -> Data {
    return try await supabase.storage
        .from("User-IDs")
        .download(path: userID.uuidString.uppercased() + "/userid.png")
}

private func normalizeRallyLogoPath(_ rawPath: String) -> String {
    var path = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
    if path.hasPrefix("/") {
        path.removeFirst()
    }
    if path.hasPrefix("RallyLogos/") {
        path = String(path.dropFirst("RallyLogos/".count))
    }
    return path
}

func getRallyImageURL(for name: String, imagePath: String? = nil) throws -> URL {
    let normalized = imagePath.map { normalizeRallyLogoPath($0) } ?? ""
    let objectPath = normalized.isEmpty ? "\(name).png" : normalized
    return try supabase.storage
        .from("RallyLogos")
        .getPublicURL(path: objectPath)
}

func invalidateCachedRallyLogo(for name: String, imagePath: String? = nil) {
    let keyByPath = rallyLogoCacheKey(name: name, imagePath: imagePath)
    let keyByName = rallyLogoCacheKey(name: name, imagePath: nil)
    for memKey in Set([keyByPath, keyByName]) {
        MemoryImageCache.shared.removeImage(forKey: memKey)
        CacheManager.shared.removeData(forKey: "\(memKey).png")
    }
}

private func isRequestCancellation(_ error: Error) -> Bool {
    if error is CancellationError { return true }
    if let urlError = error as? URLError, urlError.code == .cancelled { return true }
    let nsError = error as NSError
    return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
}

// MARK: - Cached Fetch Helpers

func getCachedRallyLogoData(
    for name: String,
    imagePath: String? = nil,
    skipWhenImagePathNil: Bool = false
) async -> Data? {
    let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let normalizedPath = imagePath.map { normalizeRallyLogoPath($0) } ?? ""

    if skipWhenImagePathNil && normalizedPath.isEmpty {
        return nil
    }
    guard !trimmedName.isEmpty || !normalizedPath.isEmpty else { return nil }

    let memKey = rallyLogoCacheKey(name: trimmedName, imagePath: normalizedPath.isEmpty ? nil : normalizedPath)
    let key = "\(memKey).png"
    let oneWeekSeconds: TimeInterval = 7 * 24 * 60 * 60
    let negativeTTLSeconds: TimeInterval = 10 * 60

    if let timestamp = CacheManager.shared.getTimestamp(forKey: key),
       Date().timeIntervalSince(timestamp) < oneWeekSeconds,
       let cachedData = CacheManager.shared.getData(forKey: key) {
        return cachedData
    }

    if CacheManager.shared.isMarkedMissing(forKey: key, ttlSeconds: negativeTTLSeconds) {
        return nil
    }

    var candidatePaths: [String] = []
    if !normalizedPath.isEmpty {
        candidatePaths.append(normalizedPath)
    }
    if !trimmedName.isEmpty {
        let nameFallback = "\(trimmedName).png"
        if !candidatePaths.contains(nameFallback) {
            candidatePaths.append(nameFallback)
        }
    }

    var sawMissingResponse = false
    for objectPath in candidatePaths {
        if Task.isCancelled { return nil }
        guard let url = try? supabase.storage.from("RallyLogos").getPublicURL(path: objectPath) else {
            continue
        }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode == 200, !data.isEmpty {
                    CacheManager.shared.saveData(data, forKey: key)
                    CacheManager.shared.saveTimestamp(Date(), forKey: key)
                    return data
                }
                if httpResponse.statusCode == 400 || httpResponse.statusCode == 404 {
                    sawMissingResponse = true
                }
            }
        } catch {
            if isRequestCancellation(error) {
                return nil
            }
            print("Error fetching rally logo for \(trimmedName): \(error)")
        }
    }

    if sawMissingResponse {
        CacheManager.shared.markMissing(forKey: key)
    }

    return CacheManager.shared.getData(forKey: key)
}

func getCachedProfileImageData(for userID: UUID) async -> Data? {
    let key = "profile_\(userID.uuidString.uppercased()).jpg"
    let oneDaySeconds: TimeInterval = 24 * 60 * 60
    let negativeTTLSeconds: TimeInterval = 5 * 60
    if let ts = CacheManager.shared.getTimestamp(forKey: key),
       Date().timeIntervalSince(ts) < oneDaySeconds,
       let cached = CacheManager.shared.getData(forKey: key), !cached.isEmpty {
        return cached
    }

    if CacheManager.shared.isMarkedMissing(forKey: key, ttlSeconds: negativeTTLSeconds) {
        return nil
    }

    guard let url = try? getProfileImageURL(for: userID) else {
        return CacheManager.shared.getData(forKey: key)
    }

    do {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let httpResponse = response as? HTTPURLResponse {
            if httpResponse.statusCode == 200, !data.isEmpty {
                CacheManager.shared.saveData(data, forKey: key)
                CacheManager.shared.saveTimestamp(Date(), forKey: key)
                return data
            }
            if httpResponse.statusCode == 400 || httpResponse.statusCode == 404 {
                CacheManager.shared.markMissing(forKey: key)
            }
        }
    } catch {
        if isRequestCancellation(error) {
            return nil
        }
        print("Error fetching profile image for \(userID): \(error)")
    }

    return CacheManager.shared.getData(forKey: key)
}

func invalidateCachedProfileImage(for userID: UUID) {
    MemoryImageCache.shared.removeImage(forKey: "profile_\(userID.uuidString.uppercased())")
    CacheManager.shared.removeData(forKey: "profile_\(userID.uuidString.uppercased()).jpg")
}

func getCachedUserIDImageData(for userID: UUID, currentUser: PersonInfo) async -> Data? {
    guard currentUser.privligeLevel == "Admin" else { return nil }
    let key = "id_\(userID.uuidString.uppercased()).png"
    if let cached = CacheManager.shared.getData(forKey: key), !cached.isEmpty {
        return cached
    }

    do {
        let downloaded = try await fetchUserIDImageData(for: userID)
        if !downloaded.isEmpty {
            CacheManager.shared.saveData(downloaded, forKey: key)
        }
        return downloaded
    } catch {
        print("Error downloading user ID image for \(userID): \(error)")
        return nil
    }
}

// MARK: - Waiver Models

struct WaiverRallyInfo: Codable {
    let name: String
}

struct Waiver: Codable, Identifiable {
    let id: UUID
    let waiver_name: String
    let waiver_content: String?
    let rallies: WaiverRallyInfo?
    
    enum CodingKeys: String, CodingKey {
        case id
        case waiver_name
        case waiver_content
        case rallies
    }
}

struct SignedWaiverRow: Codable {
    let waiver_id: UUID
    let user_id: UUID
}

struct UserWaiversResult {
    let pending: [Waiver]
    let signed: [Waiver]
}

// MARK: - Waiver Fetching

func fetchUserWaivers(for userID: UUID) async throws -> UserWaiversResult {
    let allWaivers: [Waiver] = try await supabase.from("waivers")
        .select("id, waiver_name, waiver_content, rallies!inner(name, rally_participants!inner(user_id))")
        .eq("rallies.rally_participants.user_id", value: userID.uuidString)
        .execute()
        .value
        
    let signedRows: [SignedWaiverRow] = (try? await supabase.from("signed_waivers")
        .select("waiver_id, user_id")
        .eq("user_id", value: userID.uuidString)
        .execute()
        .value) ?? []
        
    let signedSet = Set(signedRows.map { $0.waiver_id })
    
    let pending = allWaivers.filter { !signedSet.contains($0.id) }
    let signed = allWaivers.filter { signedSet.contains($0.id) }
    
    return UserWaiversResult(pending: pending, signed: signed)
}

// MARK: - Rally Pending Requests & UGC Moderation Helpers

func fetchPendingRallyRequestIds(for userID: UUID) async -> Set<UUID> {
    struct ReqIdRow: Decodable {
        let rally_id: UUID
    }
    let rows: [ReqIdRow] = (try? await supabase.from("rally_requests")
        .select("rally_id")
        .eq("user_id", value: userID.uuidString)
        .execute()
        .value) ?? []
    return Set(rows.map { $0.rally_id })
}

func fetchBlockedUserIds(for userID: UUID) async -> Set<UUID> {
    let rows: [BlockedUserRow] = (try? await supabase.from("blocked_users")
        .select()
        .eq("blocker_id", value: userID.uuidString)
        .execute()
        .value) ?? []
    return Set(rows.map { $0.blockedId })
}

func fetchBlockedProfiles(for userID: UUID) async -> [PersonInfo] {
    let ids = Array(await fetchBlockedUserIds(for: userID))
    guard !ids.isEmpty else { return [] }
    let rows: [SupabasePersonRow] = (try? await supabase.from("profiles")
        .select()
        .in("id", values: ids.map { $0.uuidString })
        .execute()
        .value) ?? []
    return rows.map { $0.toPersonInfo() }
}

func blockUser(blockerId: UUID, blockedId: UUID) async -> Bool {
    do {
        try await supabase.from("blocked_users")
            .upsert(BlockedUserInsertRow(blocker_id: blockerId, blocked_id: blockedId))
            .execute()
        return true
    } catch {
        print("Error blocking user: \(error)")
        return false
    }
}

func unblockUser(blockerId: UUID, blockedId: UUID) async -> Bool {
    do {
        try await supabase.from("blocked_users")
            .delete()
            .eq("blocker_id", value: blockerId.uuidString)
            .eq("blocked_id", value: blockedId.uuidString)
            .execute()
        return true
    } catch {
        print("Error unblocking user: \(error)")
        return false
    }
}

func submitReport(_ report: ReportInsertRow) async -> Bool {
    do {
        try await supabase.from("reports")
            .insert(report)
            .execute()
        return true
    } catch {
        print("Error submitting report: \(error)")
        return false
    }
}

func fetchPendingReports() async -> [ReportRow] {
    let rows: [ReportRow] = (try? await supabase.from("reports")
        .select()
        .eq("status", value: "pending")
        .order("created_at", ascending: false)
        .execute()
        .value) ?? []
    return rows
}

func resolveReport(reportId: UUID, status: String, reviewerId: UUID) async {
    struct ResolveRow: Encodable {
        let status: String
        let reviewed_by: UUID
        let resolved_at: String
    }
    _ = try? await supabase.from("reports")
        .update(ResolveRow(status: status, reviewed_by: reviewerId, resolved_at: ISO8601DateFormatter().string(from: Date())))
        .eq("id", value: reportId.uuidString)
        .execute()
}

func adminDeleteMessage(messageId: UUID) async {
    _ = try? await supabase.from("read_receipts")
        .delete()
        .eq("message_id", value: messageId.uuidString)
        .execute()
    _ = try? await supabase.from("messages")
        .delete()
        .eq("id", value: messageId.uuidString)
        .execute()
}

func adminSetUserPrivilege(targetUserId: UUID, privilegeLevel: String) async {
    struct PrivRow: Encodable {
        let privilege_level: String
    }
    _ = try? await supabase.from("profiles")
        .update(PrivRow(privilege_level: privilegeLevel))
        .eq("id", value: targetUserId.uuidString)
        .execute()
}

// MARK: - AI Summarization

struct AISummaryResponse: Codable {
    let summary: String?
    let error: String?
}

func fetchAISummary() async throws -> String {
    // 1. Get current session to pass token
    let session = try await supabase.auth.session
    let accessToken = session.accessToken
    
    // 2. Build Request
    guard let url = URL(string: "https://api-nas-rally.mayflower-paradise.us/functions/v1/ai-summarization") else {
        throw URLError(.badURL)
    }
    
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    
    // 3. Send Request
    let (data, response) = try await URLSession.shared.data(for: request)
    
    guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? -1
        let responseString = String(data: data, encoding: .utf8) ?? "Unable to decode response string"
        print("Edge Function Error - Status: \(statusCode), Body: \(responseString)")
        
        if let errorResponse = try? JSONDecoder().decode(AISummaryResponse.self, from: data), let errorMessage = errorResponse.error {
             throw NSError(domain: "SupabaseEdgeFunction", code: 1, userInfo: [NSLocalizedDescriptionKey: errorMessage])
        }
        throw URLError(.badServerResponse)
    }
    
    let result = try JSONDecoder().decode(AISummaryResponse.self, from: data)
    
    guard let summary = result.summary else {
        throw NSError(domain: "SupabaseEdgeFunction", code: 2, userInfo: [NSLocalizedDescriptionKey: "No summary returned"])
    }
    
    return summary
}

