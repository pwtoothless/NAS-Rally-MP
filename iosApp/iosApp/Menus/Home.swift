//
//  Home.swift
//  NAS Rally
//

import SwiftUI

struct HomeView: View {
    @Binding var person: PersonInfo
    @State private var profileImageData: Data? = nil

    // AI Summary State
    @State private var aiSummary: String? = nil
    @State private var isLoadingSummary: Bool = false
    @State private var gradientOffset: CGFloat = -1.0
    @State private var restrictMessage: String? = nil

    // Gradient colors matching themes
    let aiGradientColors = [
        Color(hexString: "#1E54B3"),
        Color(hexString: "#C11326")
    ]

    var body: some View {
        ScrollView {
            VStack {
                HStack {
                    Text("Home")
                        .font(.title2)
                        .bold()
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)

                // Main Page Profile Card
                HStack {
                    if let data = profileImageData, let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 100, height: 100)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .foregroundStyle(.gray)
                            .frame(width: 100, height: 100)
                    }

                    Text("Hi, " + person.name.replacingOccurrences(of: "\"", with: ""))
                        .padding()
                        .font(.headline)
                }
                .foregroundColor(.primary)
                .frame(maxWidth: 330, alignment: .center)
                .frame(height: 150)
                .glassEffectCompat(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .padding(.horizontal, 16)

                // AI Summary Section
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundStyle(
                                LinearGradient(
                                    colors: aiGradientColors,
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        VStack(alignment: .leading) {
                            Text("AI Notification Summary - Beta")
                                .font(.headline)
                                .bold()
                            Text("This is AI (processed via OpenRouter) and it may make mistakes")
                                .italic()
                                .font(.footnote)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 24)

                    if !person.aiSummariesEnabled {
                        Text("AI Summaries are disabled in Settings.")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 16)
                    } else if isLoadingSummary {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        aiGradientColors[0].opacity(0.3),
                                        aiGradientColors[1].opacity(0.6),
                                        aiGradientColors[0].opacity(0.3)
                                    ]),
                                    startPoint: UnitPoint(x: gradientOffset, y: 0),
                                    endPoint: UnitPoint(x: gradientOffset + 1, y: 0)
                                )
                            )
                            .frame(height: 100)
                            .padding(.horizontal, 16)
                            .onAppear {
                                withAnimation(Animation.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                                    gradientOffset = 1.0
                                }
                            }
                    } else if let summary = aiSummary {
                        Text(summary)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(UIColor.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .padding(.horizontal, 16)
                    } else {
                        Text("Pull down to refresh your summary.")
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 16)
                    }

                    if let restrict = restrictMessage {
                        Text(restrict)
                            .font(.caption)
                            .foregroundColor(.red)
                            .padding(.horizontal, 16)
                    }
                }

                Spacer()
            }
        }
        .refreshable {
            await loadAISummary(forceRefresh: true)
        }
        .task {
            guard !person.isTestUser else { return }
            self.profileImageData = await getCachedProfileImageData(for: person.id)
            await loadAISummary(forceRefresh: false)
        }
    }

    // MARK: - AI Summary Logic

    private func loadAISummary(forceRefresh: Bool) async {
        guard !person.isTestUser && person.aiSummariesEnabled else { return }

        let defaults = UserDefaults.standard
        let lastFetchKey = "aiSummaryLastFetch_\(person.id.uuidString)"
        let summaryKey = "aiSummaryText_\(person.id.uuidString)"

        let lastFetchTime = defaults.object(forKey: lastFetchKey) as? Date
        let cachedSummary = defaults.string(forKey: summaryKey)

        let now = Date()
        let timeSinceLastFetch = lastFetchTime.map { now.timeIntervalSince($0) } ?? .infinity

        // 6 hours = 21600 seconds, 30 mins = 1800 seconds
        let shouldFetch: Bool

        if forceRefresh {
            if timeSinceLastFetch > 1800 {
                shouldFetch = true
                restrictMessage = nil
            } else {
                shouldFetch = false
                let remainingSec = max(1, Int(1800 - timeSinceLastFetch))
                let mins = remainingSec / 60
                let secs = remainingSec % 60
                restrictMessage = "Please wait \(mins) minute(s) and \(secs) second(s) before refreshing again."
            }
        } else {
            restrictMessage = nil
            shouldFetch = (cachedSummary == nil || timeSinceLastFetch > 21600)
        }

        if !shouldFetch {
            if let cached = cachedSummary {
                self.aiSummary = cached
            }
            return
        }

        if !forceRefresh {
            isLoadingSummary = true
        }

        defer {
            if !forceRefresh {
                isLoadingSummary = false
            }
        }

        do {
            let fetchedSummary = try await Task.detached {
                return try await fetchAISummary()
            }.value

            defaults.set(now, forKey: lastFetchKey)
            defaults.set(fetchedSummary, forKey: summaryKey)

            self.aiSummary = fetchedSummary
        } catch {
            print("Failed to fetch AI Summary: \(error)")
            if let cached = cachedSummary {
                self.aiSummary = cached
            } else {
                self.aiSummary = "Failed to load summary."
            }
        }
    }
}
