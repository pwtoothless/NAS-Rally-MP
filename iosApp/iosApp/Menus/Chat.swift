//
//  Chat.swift
//  NAS Rally
//

import SwiftUI
import Supabase
import Shared

struct ChatView: View {
    @Binding var person: PersonInfo
    @State private var availableRallies: [RallyRow] = []
    @State private var selectedRallyID: UUID? = nil
    @State private var viewModels: [UUID: ChatViewModel] = [:]
    @State private var blockedUserIds: Set<UUID> = []
    @State private var isSidebarPresented: Bool = false
    @State private var isLoading: Bool = false

    struct RallyRow: Codable, Identifiable, Hashable {
        let id: UUID
        let name: String
    }

    var body: some View {
        Group {
                GeometryReader { geometry in
                    let isPortrait = geometry.size.height > geometry.size.width
                    let sidebarWidth: CGFloat = 320

                    ZStack(alignment: .leading) {
                        if isPortrait {
                            VStack(spacing: 0) {
                                if let selectedRally = availableRallies.first(where: { $0.id == selectedRallyID }),
                                   let vm = viewModels[selectedRally.id] {
                                    MessageThreadView(
                                        person: $person,
                                        viewModel: vm,
                                        groupName: selectedRally.name,
                                        blockedUserIds: $blockedUserIds,
                                        onChatsTap: {
                                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                isSidebarPresented.toggle()
                                            }
                                        }
                                    )
                                    .id(selectedRally.id)
                                } else {
                                    HStack {
                                        Button(action: {
                                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                                isSidebarPresented.toggle()
                                            }
                                        }) {
                                            HStack(spacing: 6) {
                                                Image(systemName: "sidebar.left")
                                                    .font(.system(size: 14, weight: .semibold))
                                                Text("Chats")
                                                    .font(.system(size: 14, weight: .semibold))
                                            }
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background {
                                                Color.clear.glassEffectCompat(in: Capsule())
                                            }
                                            .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.5))
                                        }
                                        .padding(.leading, 16)
                                        .padding(.top, 12)

                                        Spacer()
                                    }

                                    ContentUnavailableView(
                                        "Select a Chat",
                                        systemImage: "bubble.left.and.bubble.right",
                                        description: Text("Tap 'Chats' in the top left to open conversations.")
                                    )
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            }

                            if isSidebarPresented {
                                Color.black.opacity(0.35)
                                    .ignoresSafeArea()
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            isSidebarPresented = false
                                        }
                                    }
                                    .transition(.opacity)

                                ChatSidebarView(
                                    availableRallies: availableRallies,
                                    selectedRallyID: $selectedRallyID,
                                    isLoading: isLoading,
                                    themeColor: person.themeColor,
                                    onSelect: {
                                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                            isSidebarPresented = false
                                        }
                                    }
                                )
                                .frame(width: min(sidebarWidth, geometry.size.width * 0.85))
                                .shadow(color: .black.opacity(0.25), radius: 10, x: 5, y: 0)
                                .transition(.move(edge: .leading))
                                .zIndex(2)
                            }
                        } else {
                            HStack(spacing: 0) {
                                ChatSidebarView(
                                    availableRallies: availableRallies,
                                    selectedRallyID: $selectedRallyID,
                                    isLoading: isLoading,
                                    themeColor: person.themeColor
                                )
                                .frame(width: sidebarWidth)

                                Divider()

                                Group {
                                    if let selectedRally = availableRallies.first(where: { $0.id == selectedRallyID }),
                                       let vm = viewModels[selectedRally.id] {
                                        MessageThreadView(
                                            person: $person,
                                            viewModel: vm,
                                            groupName: selectedRally.name,
                                            blockedUserIds: $blockedUserIds,
                                            onChatsTap: nil
                                        )
                                        .id(selectedRally.id)
                                    } else {
                                        ContentUnavailableView(
                                            "Select a Chat",
                                            systemImage: "bubble.left.and.bubble.right",
                                            description: Text("Choose a conversation from the left column to start messaging.")
                                        )
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: isSidebarPresented)
                    .task {
                        await fetchJoinedRallies(isPortrait: isPortrait)
                    }
                    .onDisappear {
                        for vm in viewModels.values {
                            vm.unsubscribe()
                        }
                    }
                }
        }
    }

    private func fetchJoinedRallies(isPortrait: Bool) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let rows: [RallyRow] = try await supabase.from("groups")
                .select("id, name, group_members!inner(user_id)")
                .eq("group_members.user_id", value: person.id.uuidString)
                .execute()
                .value

            let blocked = await fetchBlockedUserIds(for: person.id)

            await MainActor.run {
                self.blockedUserIds = blocked
                self.availableRallies = rows
                let validIds = Set(rows.map(\.id))
                for (gid, vm) in self.viewModels where !validIds.contains(gid) {
                    vm.unsubscribe()
                    self.viewModels.removeValue(forKey: gid)
                }
                for row in rows {
                    if let existing = self.viewModels[row.id] {
                        existing.ensureSubscribed()
                    } else {
                        self.viewModels[row.id] = ChatViewModel(client: supabase, groupId: row.id)
                    }
                }
                if let currentId = selectedRallyID, !validIds.contains(currentId) {
                    selectedRallyID = nil
                }
                if selectedRallyID == nil, let first = rows.first {
                    selectedRallyID = first.id
                }
                if selectedRallyID == nil && !rows.isEmpty && isPortrait {
                    isSidebarPresented = true
                }
            }
        } catch {
            print("Error loading joined groups: \(error)")
        }
    }
}

// MARK: - Left Chat Column View
struct ChatSidebarView: View {
    let availableRallies: [ChatView.RallyRow]
    @Binding var selectedRallyID: UUID?
    let isLoading: Bool
    var themeColor: Color = .blue
    var onSelect: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Messages")
                    .font(.title2)
                    .fontWeight(.bold)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Divider()

            if isLoading {
                VStack {
                    Spacer()
                    ProgressView("Loading chats...")
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if availableRallies.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "bubble.left.and.bubble.right.slash")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("No active group chats found")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(availableRallies) { rally in
                            let isSelected = selectedRallyID == rally.id
                            Button(action: {
                                selectedRallyID = rally.id
                                onSelect?()
                            }) {
                                HStack(spacing: 14) {
                                    CachedRallyLogoView(name: rally.name)
                                        .scaledToFit()
                                        .frame(width: 48, height: 48)
                                        .clipShape(Circle())

                                    Text(rally.name)
                                        .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                                        .foregroundColor(isSelected ? .primary : .primary.opacity(0.85))

                                    Spacer()

                                    if isSelected {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(themeColor)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(isSelected ? themeColor.opacity(0.12) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 8)
                        }
                    }
                    .padding(.vertical, 8)
                }
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }
}

// MARK: - Message Thread View
struct MessageThreadView: View {
    @Binding var person: PersonInfo
    @ObservedObject var viewModel: ChatViewModel
    let groupName: String
    @Binding var blockedUserIds: Set<UUID>
    let onChatsTap: (() -> Void)?

    @State private var messageInput: String = ""
    @FocusState private var isInputFocused: Bool
    @State private var selectedProfile: PersonInfo? = nil
    @State private var selectedMessageForReceipts: Message? = nil
    @State private var messageToReport: Message? = nil
    @State private var userToReport: PersonInfo? = nil
    @State private var statusAlertMessage: String? = nil

    var visibleMessages: [Message] {
        viewModel.messages.filter { !blockedUserIds.contains($0.senderId) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    if viewModel.canLoadMore && !visibleMessages.isEmpty {
                        Button("Load Older Messages") {
                            Task {
                                await viewModel.loadMessages(isRefresh: false, currentUserId: person.id)
                            }
                        }
                        .font(.caption)
                        .buttonStyle(.bordered)
                        .padding(.vertical, 6)
                    }

                    ForEach(visibleMessages.reversed()) { message in
                        let senderProfile = viewModel.profilesMap[message.senderId]
                        let receipts = viewModel.readReceipts[message.id] ?? []
                        let totalMembers = viewModel.groupMembers.count

                        MessageBubble(
                            message: message,
                            isCurrentUser: message.senderId == person.id,
                            senderProfile: senderProfile,
                            receipts: receipts,
                            totalMembers: totalMembers,
                            themeColor: person.themeColor,
                            onAvatarTap: {
                                selectedProfile = senderProfile ?? PersonInfo(
                                    id: message.senderId,
                                    name: "User",
                                    theme: "Auto",
                                    bio: "",
                                    privligeLevel: "User",
                                    tos: true,
                                    instaHandle: "",
                                    carModel: "",
                                    phoneNumber: ""
                                )
                            },
                            onReceiptTap: {
                                selectedMessageForReceipts = message
                            },
                            onReportMessage: {
                                messageToReport = message
                            },
                            onBlockUser: {
                                Task {
                                    if await blockUser(blockerId: person.id, blockedId: message.senderId) {
                                        blockedUserIds.insert(message.senderId)
                                        statusAlertMessage = "User blocked. Their messages are now hidden."
                                    }
                                }
                            }
                        )
                        .id(message.id)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .scrollDismissesKeyboard(.interactively)
            .defaultScrollAnchor(.bottom)
            .refreshable {
                await viewModel.loadMessages(isRefresh: false, currentUserId: person.id)
            }
            .safeAreaInset(edge: .top) {
                messagesHeaderView
            }
            .safeAreaInset(edge: .bottom) {
                inputBarView
            }
            .onChange(of: visibleMessages.count) {
                Task {
                    await viewModel.markMessagesAsRead(currentUserId: person.id)
                }
                withAnimation(.easeOut(duration: 0.25)) {
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
            }
            .onChange(of: isInputFocused) {
                if isInputFocused {
                    Task {
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        withAnimation(.easeOut(duration: 0.25)) {
                            proxy.scrollTo("bottom", anchor: .bottom)
                        }
                    }
                }
            }
            .onAppear {
                ActiveChatTracker.shared.setActiveGroup(groupId: viewModel.groupId.uuidString)
                NotificationManager.shared.resetGroupMessageCount(groupId: viewModel.groupId.uuidString)
                proxy.scrollTo("bottom", anchor: .bottom)
            }
            .onDisappear {
                ActiveChatTracker.shared.setActiveGroup(groupId: nil)
            }
        }
        .task {
            await viewModel.loadMessages(isRefresh: true, currentUserId: person.id)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $selectedProfile) { user in
            ChatMemberProfileSheet(
                user: user,
                isSelf: user.id == person.id,
                isBlocked: blockedUserIds.contains(user.id),
                onReport: {
                    selectedProfile = nil
                    userToReport = user
                },
                onBlock: {
                    Task {
                        if await blockUser(blockerId: person.id, blockedId: user.id) {
                            blockedUserIds.insert(user.id)
                            selectedProfile = nil
                            statusAlertMessage = "\(user.name) has been blocked."
                        }
                    }
                }
            )
        }
        .sheet(item: $selectedMessageForReceipts) { msg in
            ReadReceiptsSheet(
                message: msg,
                viewModel: viewModel,
                onSelectUser: { p in
                    selectedProfile = p
                }
            )
        }
        .sheet(item: $messageToReport) { msg in
            ReportContentSheet(
                title: "Report Message",
                subtitle: "\"\(msg.content.prefix(80))\""
            ) { reason, details in
                Task {
                    let ok = await submitReport(
                        ReportInsertRow(
                            reporter_id: person.id,
                            reported_user_id: msg.senderId,
                            message_id: msg.id,
                            group_id: viewModel.groupId,
                            message_excerpt: String(msg.content.prefix(200)),
                            reason: reason.rawValue,
                            details: details.isEmpty ? nil : details
                        )
                    )
                    statusAlertMessage = ok
                        ? "Report submitted. Thank you for helping keep the community safe."
                        : "Failed to submit report. Please try again."
                }
            }
        }
        .sheet(item: $userToReport) { target in
            ReportContentSheet(
                title: "Report \(target.name)",
                subtitle: "Report abusive behavior or objectionable profile content."
            ) { reason, details in
                Task {
                    let ok = await submitReport(
                        ReportInsertRow(
                            reporter_id: person.id,
                            reported_user_id: target.id,
                            message_id: nil,
                            group_id: viewModel.groupId,
                            message_excerpt: nil,
                            reason: reason.rawValue,
                            details: details.isEmpty ? nil : details
                        )
                    )
                    statusAlertMessage = ok
                        ? "User report submitted for admin review."
                        : "Failed to submit report. Please try again."
                }
            }
        }
        .alert("Notice", isPresented: Binding(
            get: { statusAlertMessage != nil },
            set: { if !$0 { statusAlertMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(statusAlertMessage ?? "")
        }
    }

    private var messagesHeaderView: some View {
        ZStack {
            VStack(spacing: 4) {
                CachedRallyLogoView(name: groupName)
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.3), lineWidth: 1))
                    .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)

                Text(groupName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .background {
                        Color.clear.glassEffectCompat(in: Capsule())
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background {
                Color.clear.glassEffectCompat(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            if let onChatsTap = onChatsTap {
                HStack {
                    Button(action: onChatsTap) {
                        HStack(spacing: 6) {
                            Image(systemName: "sidebar.left")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Chats")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background {
                            Color.clear.glassEffectCompat(in: Capsule())
                        }
                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.5))
                    }
                    .padding(.leading, 16)

                    Spacer()
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var inputBarView: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField("Message", text: $messageInput, axis: .vertical)
                .font(.body)
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.vertical, 8)
                .padding(.leading, 14)

            Button(action: sendMessage) {
                Image(systemName: "arrow.up.circle.fill")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .foregroundStyle(
                        messageInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? Color.gray.opacity(0.4)
                        : person.themeColor
                    )
            }
            .disabled(messageInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .padding(.trailing, 6)
            .padding(.bottom, 4)
        }
        .background {
            Color.clear.glassEffectCompat(in: Capsule())
        }
        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 0.5))
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private func sendMessage() {
        let trimmed = messageInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        Task {
            let err = await viewModel.sendMessage(trimmed, senderId: person.id)
            await MainActor.run {
                if let err {
                    statusAlertMessage = err
                } else {
                    messageInput = ""
                }
            }
        }
    }
}

// MARK: - Message Bubble View
struct MessageBubble: View {
    let message: Message
    let isCurrentUser: Bool
    let senderProfile: PersonInfo?
    let receipts: [ReadReceipt]
    let totalMembers: Int
    var themeColor: Color = .blue
    let onAvatarTap: () -> Void
    let onReceiptTap: () -> Void
    var onReportMessage: () -> Void = {}
    var onBlockUser: () -> Void = {}

    var firstName: String {
        let name = senderProfile?.name.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if name.isEmpty { return "User" }
        return String(name.split(separator: " ").first ?? "User")
    }

    var readCount: Int {
        Set(receipts.map { $0.userId }).count
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            if isCurrentUser {
                Spacer(minLength: 30)
            } else {
                Button(action: onAvatarTap) {
                    VStack(spacing: 2) {
                        CachedProfileImageView(userID: message.senderId)
                            .frame(width: 28, height: 28)
                            .clipShape(Circle())

                        Text(firstName)
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                Text(message.content)
                    .font(.body)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isCurrentUser ? themeColor : Color(uiColor: .secondarySystemBackground))
                    .foregroundColor(isCurrentUser ? .white : .primary)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contextMenu {
                        if !isCurrentUser {
                            Button(action: onReportMessage) {
                                Label("Report Message", systemImage: "flag")
                            }
                            Button(role: .destructive, action: onBlockUser) {
                                Label("Block User", systemImage: "hand.raised")
                            }
                        }
                    }

                HStack(spacing: 6) {
                    Text(message.createdAt.formatted(date: .omitted, time: .shortened))
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Button(action: onReceiptTap) {
                        Text("\(readCount)/\(max(totalMembers, 1))")
                            .font(.caption2)
                            .fontWeight(.bold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(themeColor.opacity(0.15))
                            .foregroundColor(themeColor)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 4)
            }

            if !isCurrentUser {
                Spacer(minLength: 30)
            }
        }
    }
}

// MARK: - Chat Member Profile & Report Sheets
struct ChatMemberProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    let user: PersonInfo
    let isSelf: Bool
    let isBlocked: Bool
    let onReport: () -> Void
    let onBlock: () -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                CachedProfileImageView(userID: user.id)
                    .frame(width: 96, height: 96)
                    .clipShape(Circle())

                Text(user.name)
                    .font(.title2)
                    .bold()

                if !user.instaHandle.isEmpty {
                    Text("@\(user.instaHandle)")
                        .font(.subheadline)
                        .foregroundColor(.blue)
                }
                if !user.carModel.isEmpty {
                    Text(user.carModel)
                        .font(.subheadline)
                }
                if !user.bio.isEmpty {
                    Text(user.bio)
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                if !isSelf {
                    HStack(spacing: 12) {
                        Button(action: onReport) {
                            Label("Report User", systemImage: "flag")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        if !isBlocked {
                            Button(role: .destructive, action: onBlock) {
                                Label("Block User", systemImage: "hand.raised")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(.top, 12)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("Member Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

struct ReportContentSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let subtitle: String
    let onSubmit: (ReportReason, String) -> Void

    @State private var selectedReason: ReportReason = .harassment
    @State private var details: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Details")) {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Section(header: Text("Reason")) {
                    Picker("Reason", selection: $selectedReason) {
                        ForEach(ReportReason.allCases) { reason in
                            Text(reason.rawValue).tag(reason)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section(header: Text("Additional Notes (Optional)")) {
                    TextField("Describe the issue...", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Submit") {
                        onSubmit(selectedReason, details.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                    .bold()
                    .foregroundColor(.red)
                }
            }
        }
    }
}

// MARK: - Read Receipts Sheet
struct ReadReceiptsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let message: Message
    @ObservedObject var viewModel: ChatViewModel
    let onSelectUser: (PersonInfo) -> Void

    var readReceipts: [ReadReceipt] {
        viewModel.readReceipts[message.id] ?? []
    }

    var readUserIds: Set<UUID> {
        Set(readReceipts.map { $0.userId })
    }

    var readMap: [UUID: ReadReceipt] {
        Dictionary(uniqueKeysWithValues: readReceipts.map { ($0.userId, $0) })
    }

    var readMembers: [PersonInfo] {
        viewModel.groupMembers.filter { readUserIds.contains($0.id) }
    }

    var unreadMembers: [PersonInfo] {
        viewModel.groupMembers.filter { !readUserIds.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section(header: Text("Read Progress")) {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text("\(readMembers.count) of \(viewModel.groupMembers.count) read")
                            .foregroundColor(.secondary)
                    }
                }

                if !readMembers.isEmpty {
                    Section(header: Text("Read By (\(readMembers.count))")) {
                        ForEach(readMembers, id: \.id) { member in
                            Button(action: {
                                dismiss()
                                onSelectUser(member)
                            }) {
                                HStack(spacing: 12) {
                                    CachedProfileImageView(userID: member.id)
                                        .frame(width: 40, height: 40)
                                        .clipShape(Circle())

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(member.name)
                                            .font(.body)
                                            .fontWeight(.medium)
                                            .foregroundColor(.primary)

                                        if let receipt = readMap[member.id] {
                                            Text(receipt.readAt.formatted(date: .numeric, time: .shortened))
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }

                                    Spacer()

                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.blue)
                                }
                            }
                        }
                    }
                }

                if !unreadMembers.isEmpty {
                    Section(header: Text("Unread (\(unreadMembers.count))")) {
                        ForEach(unreadMembers, id: \.id) { member in
                            Button(action: {
                                dismiss()
                                onSelectUser(member)
                            }) {
                                HStack(spacing: 12) {
                                    CachedProfileImageView(userID: member.id)
                                        .frame(width: 40, height: 40)
                                        .clipShape(Circle())

                                    Text(member.name)
                                        .font(.body)
                                        .fontWeight(.medium)
                                        .foregroundColor(.primary)

                                    Spacer()

                                    Text("Unread")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Read Status")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
