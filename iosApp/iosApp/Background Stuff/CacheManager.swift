import Foundation
import SwiftUI

// Cache version for invalidation - must match shared CacheVersion.CURRENT
// Update this when deploying breaking changes to invalidate all caches
let cacheVersion = "v1.0.0"

private func versionedKey(_ key: String) -> String {
    return "\(cacheVersion)_\(key)"
}

func sanitizeCacheKeyComponent(_ raw: String) -> String {
    return raw.replacingOccurrences(of: "[^a-zA-Z0-9_-]", with: "_", options: .regularExpression)
}

func rallyLogoCacheKey(name: String, imagePath: String? = nil) -> String {
    let trimmedPath = imagePath?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let source = trimmedPath.isEmpty ? name : trimmedPath
    return "rally_logo_\(sanitizeCacheKeyComponent(source))"
}

/// In-memory image cache singleton wrapper around `NSCache`.
final class MemoryImageCache: @unchecked Sendable {
    static let shared = MemoryImageCache()
    private let cache = NSCache<NSString, UIImage>()

    func image(forKey key: String) -> UIImage? {
        return cache.object(forKey: versionedKey(key) as NSString)
    }

    func setImage(_ image: UIImage, forKey key: String) {
        cache.setObject(image, forKey: versionedKey(key) as NSString)
    }

    func removeImage(forKey key: String) {
        cache.removeObject(forKey: versionedKey(key) as NSString)
    }
}

/// Local disk cache manager writing binary blob files to iOS caches directory.
final class CacheManager: Sendable {
    static let shared = CacheManager()

    private var cacheDirectoryURL: URL {
        let fm = FileManager.default
        let urls = fm.urls(for: .cachesDirectory, in: .userDomainMask)
        let dir = urls[0].appendingPathComponent("nasrally_disk_cache", isDirectory: true)
        if !fm.fileExists(atPath: dir.path) {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: nil)
        }
        return dir
    }

    private func fileURL(forKey key: String) -> URL {
        return cacheDirectoryURL.appendingPathComponent(versionedKey(key))
    }

    private func metaURL(forKey key: String) -> URL {
        return cacheDirectoryURL.appendingPathComponent("\(versionedKey(key)).meta")
    }

    private func missingURL(forKey key: String) -> URL {
        return cacheDirectoryURL.appendingPathComponent("\(versionedKey(key)).missing")
    }

    func getData(forKey key: String) -> Data? {
        let url = fileURL(forKey: key)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try? Data(contentsOf: url)
    }

    func saveData(_ data: Data, forKey key: String) {
        let url = fileURL(forKey: key)
        try? data.write(to: url, options: .atomic)
        clearMissing(forKey: key)
    }

    func getTimestamp(forKey key: String) -> Date? {
        let mUrl = metaURL(forKey: key)
        if let metaData = try? Data(contentsOf: mUrl),
           let str = String(data: metaData, encoding: .utf8),
           let timeInterval = Double(str.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return Date(timeIntervalSince1970: timeInterval)
        }
        let url = fileURL(forKey: key)
        if let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
           let date = attributes[.modificationDate] as? Date {
            return date
        }
        return nil
    }

    func saveTimestamp(_ date: Date, forKey key: String) {
        let mUrl = metaURL(forKey: key)
        let str = String(date.timeIntervalSince1970)
        if let data = str.data(using: .utf8) {
            try? data.write(to: mUrl, options: .atomic)
        }
    }

    func markMissing(forKey key: String) {
        let url = missingURL(forKey: key)
        let str = String(Date().timeIntervalSince1970)
        if let data = str.data(using: .utf8) {
            try? data.write(to: url, options: .atomic)
        }
    }

    func isMarkedMissing(forKey key: String, ttlSeconds: TimeInterval = 600) -> Bool {
        let url = missingURL(forKey: key)
        guard let data = try? Data(contentsOf: url),
              let str = String(data: data, encoding: .utf8),
              let interval = Double(str.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return false
        }
        return Date().timeIntervalSince(Date(timeIntervalSince1970: interval)) < ttlSeconds
    }

    func clearMissing(forKey key: String) {
        try? FileManager.default.removeItem(at: missingURL(forKey: key))
    }

    func removeData(forKey key: String) {
        let fm = FileManager.default
        try? fm.removeItem(at: fileURL(forKey: key))
        try? fm.removeItem(at: metaURL(forKey: key))
        try? fm.removeItem(at: missingURL(forKey: key))
    }
}

struct CachedRallyLogoView: View {
    let name: String
    var imagePath: String? = nil
    var skipWhenImagePathNil: Bool = false

    @State private var uiImage: UIImage? = nil
    @State private var loadedKey: String = ""

    private var cacheKey: String {
        rallyLogoCacheKey(name: name, imagePath: imagePath)
    }

    var body: some View {
        Group {
            if let image = uiImage, loadedKey == cacheKey {
                Image(uiImage: image)
                    .resizable()
            } else {
                Image(systemName: "car.fill")
                    .font(.system(size: 36))
                    .foregroundColor(.gray)
                    .opacity(0.3)
            }
        }
        .onAppear {
            syncFromMemoryCache()
        }
        .task(id: "\(cacheKey)|\(skipWhenImagePathNil)") {
            let key = cacheKey
            if let cached = MemoryImageCache.shared.image(forKey: key) {
                await MainActor.run {
                    self.uiImage = cached
                    self.loadedKey = key
                }
                return
            }

            await MainActor.run {
                if self.loadedKey != key {
                    self.uiImage = nil
                    self.loadedKey = key
                }
            }

            guard !Task.isCancelled else { return }
            if let data = await getCachedRallyLogoData(
                for: name,
                imagePath: imagePath,
                skipWhenImagePathNil: skipWhenImagePathNil
            ),
               !Task.isCancelled,
               let img = UIImage(data: data) {
                MemoryImageCache.shared.setImage(img, forKey: key)
                await MainActor.run {
                    if self.cacheKey == key {
                        self.uiImage = img
                        self.loadedKey = key
                    }
                }
            }
        }
    }

    private func syncFromMemoryCache() {
        let key = cacheKey
        if let cached = MemoryImageCache.shared.image(forKey: key) {
            self.uiImage = cached
            self.loadedKey = key
        } else {
            self.uiImage = nil
            self.loadedKey = key
        }
    }
}

struct CachedProfileImageView: View {
    let userID: UUID
    @State private var uiImage: UIImage? = nil
    @State private var loadedKey: String = ""

    private var cacheKey: String {
        "profile_\(userID.uuidString.uppercased())"
    }

    var body: some View {
        Group {
            if let image = uiImage, loadedKey == cacheKey {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.gray)
            }
        }
        .onAppear {
            syncFromMemoryCache()
        }
        .task(id: userID) {
            let key = cacheKey
            if let cached = MemoryImageCache.shared.image(forKey: key) {
                await MainActor.run {
                    self.uiImage = cached
                    self.loadedKey = key
                }
                return
            }

            await MainActor.run {
                if self.loadedKey != key {
                    self.uiImage = nil
                    self.loadedKey = key
                }
            }

            guard !Task.isCancelled else { return }
            if let data = await getCachedProfileImageData(for: userID),
               !Task.isCancelled,
               let img = UIImage(data: data) {
                MemoryImageCache.shared.setImage(img, forKey: key)
                await MainActor.run {
                    if self.cacheKey == key {
                        self.uiImage = img
                        self.loadedKey = key
                    }
                }
            }
        }
    }

    private func syncFromMemoryCache() {
        let key = cacheKey
        if let cached = MemoryImageCache.shared.image(forKey: key) {
            self.uiImage = cached
            self.loadedKey = key
        } else {
            self.uiImage = nil
            self.loadedKey = key
        }
    }
}
