//
//  Rallies.swift
//  NAS Rally
//

import SwiftUI
import Supabase
import UIKit

struct DatabaseRally: Codable, Identifiable {
    let id: UUID
    let name: String
    let description: String?
    let event_start: String?
    let event_end: String?
    let event_image: String?
    let event_cost: Double?
}

struct RalliesView: View {
    @Binding var person: PersonInfo
    @State private var allRallies: [DatabaseRally] = []
    @State private var pendingRequestIds: Set<UUID> = []
    @State private var isLoading = false
    @State private var selectedRally: DatabaseRally? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                if isLoading && allRallies.isEmpty {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Loading rallies...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else if allRallies.isEmpty {
                    ContentUnavailableView(
                        "No Rallies Available",
                        systemImage: "car.2",
                        description: Text("Check back soon for upcoming NAS Rally events.")
                    )
                } else {
                    List(allRallies) { rally in
                        Button(action: {
                            selectedRally = rally
                        }) {
                            HStack(spacing: 14) {
                                CachedRallyLogoView(
                                    name: rally.name,
                                    imagePath: rally.event_image,
                                    skipWhenImagePathNil: true
                                )
                                    .scaledToFit()
                                    .frame(width: 50, height: 50)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(rally.name)
                                        .font(.headline)
                                        .foregroundColor(.primary)

                                    let isJoined = person.rallieNames.contains(rally.name)
                                    let isPending = pendingRequestIds.contains(rally.id)
                                    HStack(spacing: 4) {
                                        Text("Join Status:")
                                            .font(.subheadline)
                                            .foregroundColor(.secondary)
                                        Text(isJoined ? "Joined" : (isPending ? "Pending Approval" : "Not Joined"))
                                            .font(.subheadline)
                                            .bold()
                                            .foregroundColor(isJoined ? .green : (isPending ? person.themeColor : .red))
                                    }
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .listStyle(.plain)
                    .refreshable {
                        await fetchAllRallies()
                    }
                }
            }
            .navigationTitle("Rallies")
            .task {
                await fetchAllRallies()
            }
            .sheet(item: $selectedRally) { rally in
                RallyUserDetailSheet(
                    rally: rally,
                    person: $person,
                    isPending: pendingRequestIds.contains(rally.id),
                    onRequestSent: {
                        pendingRequestIds.insert(rally.id)
                    }
                )
            }
        }
    }

    private func fetchAllRallies() async {
        isLoading = true
        do {
            let rows: [DatabaseRally] = try await supabase.from("rallies")
                .select()
                .execute()
                .value
            self.allRallies = rows
            self.pendingRequestIds = await fetchPendingRallyRequestIds(for: person.id)
            if let refreshedPerson = try? await fetchCurrentProfile() {
                self.person = refreshedPerson
            }
        } catch {
            print("Error loading rallies: \(error)")
        }
        isLoading = false
    }
}

struct RallyUserDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let rally: DatabaseRally
    @Binding var person: PersonInfo
    var isPending: Bool = false
    var onRequestSent: () -> Void = {}

    @State private var attendeeCount = 0
    @State private var isLoadingCount = false
    @State private var isSendingRequest = false
    @State private var showToast = false
    @State private var toastMessage = ""
    @State private var calendarAlertMessage: String? = nil
    @State private var showCalendarSettingsOption = false

    var isJoined: Bool {
        person.rallieNames.contains(rally.name)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    CachedRallyLogoView(
                        name: rally.name,
                        imagePath: rally.event_image,
                        skipWhenImagePathNil: true
                    )
                        .scaledToFit()
                        .frame(width: 90, height: 90)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .shadow(radius: 4)

                    Spacer()

                    Text(rally.name)
                        .font(.title2)
                        .bold()
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 10)

                    Spacer()

                    VStack(alignment: .center, spacing: 4) {
                        if isLoadingCount {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else {
                            Text("\(attendeeCount)")
                                .font(.title3)
                                .bold()
                                .foregroundColor(person.themeColor)

                            Text("Attending")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 8)
                    .frame(width: 70)
                }
                .padding(.horizontal)
                .padding(.vertical, 20)
                .background(Color.primary.opacity(0.02))

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Image(systemName: "calendar")
                                .foregroundColor(person.themeColor)
                            Text(rally.event_start.map { "\($0) — \(rally.event_end ?? "")" } ?? "Event Schedule")
                                .font(.subheadline)
                                .fontWeight(.medium)

                            Spacer()

                            Button(action: {
                                CalendarManager.shared.addEventToCalendar(
                                    title: rally.name,
                                    description: rally.description ?? "",
                                    startDateStr: rally.event_start,
                                    endDateStr: rally.event_end
                                ) { success, message in
                                    showCalendarSettingsOption = !success && message.contains("Settings")
                                    calendarAlertMessage = message
                                }
                            }) {
                                Label("Add", systemImage: "calendar.badge.plus")
                                    .font(.caption)
                                    .bold()
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(person.themeColor.opacity(0.15))
                                    .foregroundColor(person.themeColor)
                                    .cornerRadius(8)
                            }
                        }
                        .padding(.top, 12)

                        if let cost = rally.event_cost {
                            HStack {
                                Image(systemName: "dollarsign.circle.fill")
                                    .foregroundColor(.green)
                                Text("Cost: $\(String(format: "%.2f", cost))")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                            }
                        }

                        Text("About the Rally")
                            .font(.headline)
                            .padding(.top, 8)

                        Text(rally.description ?? "Welcome to the \(rally.name) rally! Join us for a thrilling experience filled with automotive adventure, scenic routes, and camaraderie with fellow car enthusiasts. Detailed maps and schedules will be provided upon approval.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .lineSpacing(4)
                    }
                    .padding(.horizontal)
                }

                Spacer()

                Button(action: {
                    sendJoinRequest()
                }) {
                    HStack {
                        if isSendingRequest {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                .padding(.trailing, 8)
                        }
                        Text(isJoined ? "Already Joined" : (isPending ? "Pending Approval" : (isSendingRequest ? "Sending Request..." : "Join Event")))
                            .bold()
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background((isJoined || isPending) ? Color.gray : person.themeColor)
                    .cornerRadius(12)
                    .shadow(color: (isJoined || isPending) ? Color.clear : person.themeColor.opacity(0.3), radius: 8, x: 0, y: 4)
                }
                .disabled(isJoined || isPending || isSendingRequest)
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .overlay {
                if showToast {
                    VStack {
                        HStack {
                            Image(systemName: "paperplane.fill")
                                .foregroundColor(person.themeColor)
                            Text(toastMessage)
                                .font(.subheadline)
                                .bold()
                            Spacer()
                        }
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 12).fill(.ultraThinMaterial))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(person.themeColor.opacity(0.3), lineWidth: 1))
                        .padding()
                        .transition(.move(edge: .top).combined(with: .opacity))

                        Spacer()
                    }
                    .animation(.spring(), value: showToast)
                }
            }
            .alert("Calendar", isPresented: Binding(
                get: { calendarAlertMessage != nil },
                set: { if !$0 { calendarAlertMessage = nil } }
            )) {
                if showCalendarSettingsOption, let url = URL(string: UIApplication.openSettingsURLString) {
                    Button("Open Settings") {
                        UIApplication.shared.open(url)
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(calendarAlertMessage ?? "")
            }
            .task {
                await fetchAttendeeCount()
            }
        }
    }

    private func fetchAttendeeCount() async {
        isLoadingCount = true
        do {
            let countResponse = try await supabase.from("rally_participants")
                .select("user_id", head: true, count: .exact)
                .eq("rally_id", value: rally.id.uuidString)
                .execute()

            self.attendeeCount = countResponse.count ?? 0
        } catch {
            print("Error loading attendee count: \(error)")
        }
        isLoadingCount = false
    }

    private func sendJoinRequest() {
        isSendingRequest = true

        Task {
            do {
                struct RallyRequestInsert: Encodable {
                    let user_id: UUID
                    let rally_id: UUID
                }

                let newRequest = RallyRequestInsert(user_id: person.id, rally_id: rally.id)

                try await supabase.from("rally_requests")
                    .insert(newRequest)
                    .execute()

                onRequestSent()
                toastMessage = "Join request sent to Admin!"
                showToast = true

                try? await Task.sleep(nanoseconds: 1_500_000_000)
                showToast = false
                dismiss()
            } catch let error as PostgrestError where error.code == "23505" {
                onRequestSent()
                toastMessage = "Join request is already pending."
                showToast = true
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                showToast = false
                dismiss()
            } catch {
                print("Failed to send request: \(error)")
                toastMessage = "Failed to send request."
                showToast = true
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                showToast = false
            }
            isSendingRequest = false
        }
    }
}
