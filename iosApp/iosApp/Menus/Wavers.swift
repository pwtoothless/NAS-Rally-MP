//
//  Wavers.swift
//  NAS Rally
//

import SwiftUI
import Supabase

struct SignedWaiverInsertRow: Encodable {
    let user_id: UUID
    let waiver_id: UUID
    let signed_name: String
    let signed_at: String
}

struct WaversView: View {
    @Binding var person: PersonInfo
    @State private var selectedTab = 0 // 0: Pending, 1: Signed
    @State private var pendingWaivers: [Waiver] = []
    @State private var signedWaivers: [Waiver] = []
    @State private var isLoading = false
    @State private var selectedWaiver: Waiver? = nil

    var body: some View {
        NavigationStack {
            if person.isTestUser {
                ContentUnavailableView(
                    "Test User",
                    systemImage: "doc.text",
                    description: Text("Waivers are unavailable while using the local test profile.")
                )
                .navigationTitle("Waivers")
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("Waivers")
                            .font(.title2)
                            .bold()
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .padding(.bottom, 12)

                    HStack(spacing: 0) {
                        tabButton(title: "Pending (\(pendingWaivers.count))", index: 0)
                        tabButton(title: "Signed (\(signedWaivers.count))", index: 1)
                    }
                    .background(Color.primary.opacity(0.05))
                    .cornerRadius(12)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)

                    if isLoading {
                        VStack(spacing: 12) {
                            ProgressView()
                            Text("Loading waivers...")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .frame(maxHeight: .infinity)
                    } else if selectedTab == 0 {
                        if pendingWaivers.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 48))
                                    .foregroundColor(.green.opacity(0.8))
                                Text("All waivers completed!")
                                    .font(.headline)
                                    .foregroundColor(.primary)
                                Text("You have signed all required event waivers.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxHeight: .infinity)
                        } else {
                            ScrollView {
                                VStack(spacing: 12) {
                                    ForEach(pendingWaivers) { waiver in
                                        Button(action: {
                                            selectedWaiver = waiver
                                        }) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    if let rallyName = waiver.rallies?.name, !rallyName.isEmpty {
                                                        Text(rallyName)
                                                            .font(.caption)
                                                            .bold()
                                                            .foregroundColor(person.themeColor)
                                                    }
                                                    Text(waiver.waiver_name)
                                                        .font(.headline)
                                                        .foregroundColor(.primary)
                                                    Text("Tap to view & sign")
                                                        .font(.caption)
                                                        .foregroundColor(.secondary)
                                                }
                                                Spacer()
                                                Image(systemName: "doc.text.fill")
                                                    .font(.title2)
                                                    .foregroundColor(person.themeColor)
                                            }
                                            .padding()
                                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        }
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        }
                    } else {
                        if signedWaivers.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "doc.text")
                                    .font(.system(size: 48))
                                    .foregroundColor(.secondary.opacity(0.6))
                                Text("No signed waivers yet.")
                                    .font(.headline)
                                    .foregroundColor(.secondary)
                            }
                            .frame(maxHeight: .infinity)
                        } else {
                            ScrollView {
                                VStack(spacing: 12) {
                                    ForEach(signedWaivers) { waiver in
                                        Button(action: {
                                            selectedWaiver = waiver
                                        }) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    if let rallyName = waiver.rallies?.name, !rallyName.isEmpty {
                                                        Text(rallyName)
                                                            .font(.caption)
                                                            .bold()
                                                            .foregroundColor(person.themeColor)
                                                    }
                                                    Text(waiver.waiver_name)
                                                        .font(.headline)
                                                        .foregroundColor(.primary)

                                                    HStack(spacing: 4) {
                                                        Image(systemName: "checkmark.circle.fill")
                                                            .foregroundColor(.green)
                                                            .font(.caption)
                                                        Text("Signed")
                                                            .font(.caption)
                                                            .bold()
                                                            .foregroundColor(.green)
                                                    }
                                                }
                                                Spacer()
                                                Image(systemName: "doc.badge.checkmark")
                                                    .font(.title2)
                                                    .foregroundColor(.green)
                                            }
                                            .padding()
                                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        }
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .task {
                    await loadWaivers()
                }
                .refreshable {
                    await loadWaivers()
                }
                .sheet(item: $selectedWaiver) { waiver in
                    WaiverDetailSheet(
                        waiver: waiver,
                        userId: person.id,
                        defaultSignerName: person.name,
                        themeColor: person.themeColor,
                        isAlreadySigned: signedWaivers.contains(where: { $0.id == waiver.id }),
                        onSigned: {
                            Task {
                                await loadWaivers()
                            }
                        }
                    )
                }
            }
        }
    }

    private func tabButton(title: String, index: Int) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedTab = index
            }
        }) {
            Text(title)
                .font(.subheadline)
                .bold()
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .foregroundColor(selectedTab == index ? .white : .primary)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(selectedTab == index ? person.themeColor : Color.clear)
                )
                .padding(2)
        }
    }

    private func loadWaivers() async {
        guard !person.isTestUser else { return }
        isLoading = true
        do {
            let result = try await fetchUserWaivers(for: person.id)
            self.pendingWaivers = result.pending
            self.signedWaivers = result.signed
        } catch {
            print("Failed to fetch waivers: \(error)")
        }
        isLoading = false
    }
}

struct WaiverDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    let waiver: Waiver
    let userId: UUID
    var defaultSignerName: String = ""
    var themeColor: Color = .blue
    let isAlreadySigned: Bool
    let onSigned: () -> Void

    @State private var isSigning = false
    @State private var signedSuccessfully = false
    @State private var agreedCheckbox = false
    @State private var typedSignature = ""
    @State private var errorMessage = ""

    var isCompleted: Bool {
        isAlreadySigned || signedSuccessfully
    }

    var canSign: Bool {
        !isSigning && !isCompleted && agreedCheckbox && typedSignature.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                if let rallyName = waiver.rallies?.name, !rallyName.isEmpty {
                    HStack(spacing: 6) {
                        Image(systemName: "flag.checkered")
                            .foregroundColor(themeColor)
                        Text(rallyName)
                            .font(.subheadline)
                            .bold()
                            .foregroundColor(themeColor)
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(themeColor.opacity(0.1))
                    .cornerRadius(8)
                }

                Text(waiver.waiver_name)
                    .font(.title2)
                    .bold()

                Divider()

                ScrollView {
                    Text(waiver.waiver_content ?? "Standard Rally Waiver Agreement and Liability Release.")
                        .font(.body)
                        .lineSpacing(4)
                        .foregroundColor(.primary)
                }

                if !isCompleted {
                    Toggle("I have read and agree to this liability waiver.", isOn: $agreedCheckbox)
                        .font(.subheadline)

                    TextField("Type Full Legal Name to Sign", text: $typedSignature)
                        .textFieldStyle(.roundedBorder)
                }

                Button(action: signWaiver) {
                    HStack {
                        if isSigning {
                            ProgressView()
                                .padding(.trailing, 8)
                        }
                        Text(isCompleted ? "Signed ✓" : "Sign & Agree to Waiver")
                            .bold()
                            .foregroundColor(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isCompleted ? Color.green : (canSign ? themeColor : Color.gray))
                    .cornerRadius(12)
                }
                .disabled(!canSign)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
            .padding()
            .navigationTitle("Waiver Agreement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func signWaiver() {
        guard canSign else { return }
        isSigning = true
        errorMessage = ""

        Task {
            do {
                let row = SignedWaiverInsertRow(
                    user_id: userId,
                    waiver_id: waiver.id,
                    signed_name: typedSignature.trimmingCharacters(in: .whitespacesAndNewlines),
                    signed_at: ISO8601DateFormatter().string(from: Date())
                )
                try await supabase.from("signed_waivers")
                    .insert(row)
                    .execute()

                signedSuccessfully = true
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                onSigned()
                dismiss()
            } catch {
                print("Failed to sign waiver: \(error)")
                errorMessage = "Failed to sign waiver: \(error.localizedDescription)"
            }
            isSigning = false
        }
    }
}
