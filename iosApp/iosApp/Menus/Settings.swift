//
//  Settings.swift
//  NAS Rally
//

import SwiftUI
import Supabase

struct SettingsView: View {
    @Binding var person: PersonInfo
    var onLogout: () -> Void = {}
    let themes = ["Auto", "Blue", "Red"]

    @State private var showChangePassword = false
    @State private var showBlockedUsers = false
    @State private var showDeleteConfirmStep1 = false
    @State private var showDeleteConfirmStep2 = false
    @State private var isDeletingOrLoggingOut = false

    var body: some View {
        NavigationStack {
            VStack {
                HStack {
                    Text("Settings")
                        .font(.title2)
                        .bold()
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 6)

                List {
                    Section {
                        NavigationLink(destination: ProfileView(person: $person)) {
                            HStack {
                                Image(systemName: "person.crop.circle.fill")
                                    .foregroundColor(person.themeColor)
                                    .padding(.leading, 10)
                                Text("Profile")
                                    .padding(.leading, 8)
                            }
                        }

                        NavigationLink(destination: IDView(person: $person)) {
                            HStack {
                                Image(systemName: "person.text.rectangle")
                                    .foregroundColor(person.themeColor)
                                    .padding(.leading, 10)
                                Text("ID Verification")
                                    .padding(.leading, 8)
                            }
                        }

                        HStack {
                            Image(systemName: "photo.artframe")
                                .foregroundColor(person.themeColor)
                                .padding(.leading, 10)

                            Picker("Select a Theme", selection: $person.theme) {
                                ForEach(themes, id: \.self) { themeName in
                                    Text(themeName)
                                }
                            }
                            .padding(.leading, 8)
                            .pickerStyle(.menu)
                            .onChange(of: person.theme) { _, newTheme in
                                Task {
                                    await updateTheme(personID: person.id, theme: newTheme)
                                }
                            }
                        }

                        if !person.isTestUser {
                            Button(action: { showChangePassword = true }) {
                                HStack {
                                    Image(systemName: "lock.fill")
                                        .foregroundColor(person.themeColor)
                                        .padding(.leading, 10)
                                    Text("Change Password")
                                        .foregroundColor(.primary)
                                        .padding(.leading, 8)
                                }
                            }

                            Button(action: { showBlockedUsers = true }) {
                                HStack {
                                    Image(systemName: "hand.raised.fill")
                                        .foregroundColor(person.themeColor)
                                        .padding(.leading, 10)
                                    Text("Blocked Users")
                                        .foregroundColor(.primary)
                                        .padding(.leading, 8)
                                }
                            }

                            Toggle(isOn: Binding(
                                get: { person.aiSummariesEnabled },
                                set: { enabled in
                                    person.aiSummariesEnabled = enabled
                                    Task {
                                        await updateAISummariesEnabled(personID: person.id, enabled: enabled)
                                    }
                                }
                            )) {
                                HStack {
                                    Image(systemName: "sparkles")
                                        .foregroundColor(person.themeColor)
                                        .padding(.leading, 10)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("AI Summaries")
                                        Text("Processed via OpenRouter")
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                    .padding(.leading, 8)
                                }
                            }
                        }
                    }

                    Section(header: Text("Legal")) {
                        Link(destination: LegalLinks.privacyPolicyURL) {
                            HStack {
                                Image(systemName: "hand.raised.square.fill")
                                    .foregroundColor(person.themeColor)
                                    .padding(.leading, 10)
                                Text("Privacy Policy")
                                    .foregroundColor(.primary)
                                    .padding(.leading, 8)
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }

                        Link(destination: LegalLinks.termsOfServiceURL) {
                            HStack {
                                Image(systemName: "doc.text.fill")
                                    .foregroundColor(person.themeColor)
                                    .padding(.leading, 10)
                                Text("Terms of Service")
                                    .foregroundColor(.primary)
                                    .padding(.leading, 8)
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    Section {
                        HStack {
                            Spacer()
                            Button("Logout") {
                                performLogout()
                            }
                            .buttonStyle(.bordered)
                            .foregroundColor(.primary)
                            .disabled(isDeletingOrLoggingOut)
                            Spacer()
                        }
                    }

                    if !person.isTestUser {
                        Section(header: Text("Danger Zone").foregroundColor(.red)) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Account Deletion")
                                    .font(.headline)
                                    .foregroundColor(.red)
                                Text("Permanently delete your account, login credentials, profile data, and uploaded photos.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)

                                Button(role: .destructive, action: {
                                    showDeleteConfirmStep1 = true
                                }) {
                                    HStack {
                                        Spacer()
                                        Text("Delete Account")
                                            .bold()
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                                .disabled(isDeletingOrLoggingOut)
                                .padding(.top, 4)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
                .glassEffectCompat(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .sheet(isPresented: $showChangePassword) {
                    ChangePasswordSheet()
                }
                .sheet(isPresented: $showBlockedUsers) {
                    BlockedUsersSheet(currentUserId: person.id)
                }
                .alert("Delete Your Account?", isPresented: $showDeleteConfirmStep1) {
                    Button("Continue", role: .destructive) {
                        showDeleteConfirmStep2 = true
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("Are you sure you want to delete your account? This will permanently erase your login credentials, profile details, profile photo, and ID document.")
                }
                .alert("FINAL WARNING: Delete Account", isPresented: $showDeleteConfirmStep2) {
                    Button("Confirm Delete Account", role: .destructive) {
                        performAccountDeletion()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This action cannot be undone. Your account, login credentials, profile info, profile photo, and ID image will be permanently deleted. Only minimal signed waiver audit records (name & timestamp) are retained for legal compliance.")
                }
            }
        }
    }

    private func performLogout() {
        isDeletingOrLoggingOut = true
        Task {
            if !person.isTestUser {
                try? await supabase.auth.signOut()
            }
            await MainActor.run {
                isDeletingOrLoggingOut = false
                onLogout()
            }
        }
    }

    private func performAccountDeletion() {
        let userId = person.id
        isDeletingOrLoggingOut = true
        Task {
            await deleteUserAccount(userId: userId)
            await MainActor.run {
                isDeletingOrLoggingOut = false
                onLogout()
            }
        }
    }
}

private struct ChangePasswordSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isSaving = false
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("New Password")) {
                    SecureField("New Password (min 6 chars)", text: $newPassword)
                    SecureField("Confirm New Password", text: $confirmPassword)
                }
                if let err = errorMessage {
                    Section {
                        Text(err)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Change Password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(isSaving ? "Saving..." : "Update") {
                        guard newPassword.count >= 6 else {
                            errorMessage = "Password must be at least 6 characters."
                            return
                        }
                        guard newPassword == confirmPassword else {
                            errorMessage = "Passwords do not match."
                            return
                        }
                        isSaving = true
                        errorMessage = nil
                        Task {
                            let err = await changePassword(newPassword: newPassword)
                            isSaving = false
                            if let err {
                                errorMessage = err
                            } else {
                                dismiss()
                            }
                        }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }
}

private struct BlockedUsersSheet: View {
    @Environment(\.dismiss) private var dismiss
    let currentUserId: UUID
    @State private var blockedProfiles: [PersonInfo] = []
    @State private var isLoading = true

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading blocked users...")
                } else if blockedProfiles.isEmpty {
                    ContentUnavailableView(
                        "No Blocked Users",
                        systemImage: "hand.raised.slash",
                        description: Text("Users you block in chat or profiles appear here.")
                    )
                } else {
                    List {
                        ForEach(blockedProfiles) { user in
                            HStack {
                                Text(user.name)
                                    .font(.body)
                                Spacer()
                                Button("Unblock") {
                                    Task {
                                        if await unblockUser(blockerId: currentUserId, blockedId: user.id) {
                                            blockedProfiles.removeAll { $0.id == user.id }
                                        }
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Blocked Users")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                isLoading = true
                blockedProfiles = await fetchBlockedProfiles(for: currentUserId)
                isLoading = false
            }
        }
    }
}
