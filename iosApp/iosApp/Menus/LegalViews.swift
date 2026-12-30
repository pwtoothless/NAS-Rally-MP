//
//  LegalViews.swift
//  NAS Rally
//

import SwiftUI

struct LegalUpdateBannerView: View {
    let pendingUpdates: PendingLegalUpdates
    var themeColor: Color = .blue
    let onReview: () -> Void

    var body: some View {
        Button(action: onReview) {
            HStack(spacing: 12) {
                Image(systemName: "doc.badge.exclamationmark")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.orange)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Policy Update Required")
                        .font(.subheadline)
                        .bold()
                        .foregroundColor(.primary)

                    Text(pendingUpdates.summaryLabel)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }

                Spacer()

                Text("Review")
                    .font(.subheadline)
                    .bold()
                    .foregroundColor(themeColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.orange.opacity(0.45), lineWidth: 1)
            )
            .cornerRadius(14)
            .shadow(color: .black.opacity(0.1), radius: 6, x: 0, y: 3)
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .buttonStyle(.plain)
    }
}

struct LegalPolicyReviewSheet: View {
    let pendingUpdates: PendingLegalUpdates
    var themeColor: Color = .blue
    let onAgree: () -> Void
    let onDeny: () -> Void

    @State private var selectedTab: Int = 0
    @State private var showDenyConfirm = false
    @Environment(\.dismiss) private var dismiss

    private var updatedDocs: [LegalDocument] {
        var list: [LegalDocument] = []
        if let tos = pendingUpdates.tosDocument { list.append(tos) }
        if let privacy = pendingUpdates.privacyDocument { list.append(privacy) }
        return list
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if updatedDocs.count > 1 {
                    Picker("Policy", selection: $selectedTab) {
                        ForEach(Array(updatedDocs.enumerated()), id: \.offset) { index, doc in
                            Text(doc.type.displayTitle).tag(index)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                } else if let first = updatedDocs.first {
                    Text("Please review the updated \(first.type.displayTitle):")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                }

                if updatedDocs.indices.contains(selectedTab) {
                    let activeDoc = updatedDocs[selectedTab]
                    ScrollView {
                        Text(LegalDocumentsManager.formatMarkdownForDisplay(activeDoc.markdown))
                            .font(.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(12)
                    .padding(.horizontal)
                }

                HStack(spacing: 12) {
                    Button("Deny") {
                        showDenyConfirm = true
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity)

                    Button("Agree") {
                        onAgree()
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(themeColor)
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
            }
            .padding(.top, 8)
            .navigationTitle("Updated Legal Policies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .alert("Decline Updated Policies?", isPresented: $showDenyConfirm) {
                Button("Back to Review", role: .cancel) { }
                Button("Sign Out", role: .destructive) {
                    onDeny()
                    dismiss()
                }
            } message: {
                Text("You must agree to the updated Terms of Service and Privacy Policy to continue using NAS Rally. Declining will sign you out.")
            }
        }
    }
}

struct LegalDocumentViewerSheet: View {
    let documentType: LegalDocumentType
    @State private var document: LegalDocument? = nil
    @State private var isLoading = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading \(documentType.displayTitle)...")
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            Text(LegalDocumentsManager.formatMarkdownForDisplay(document?.markdown ?? ""))
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Link(
                                "Open Web Version",
                                destination: documentType == .termsOfService
                                    ? LegalLinks.termsOfServiceURL
                                    : LegalLinks.privacyPolicyURL
                            )
                            .font(.subheadline)
                        }
                        .padding()
                    }
                }
            }
            .navigationTitle(documentType.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .task {
                document = await LegalDocumentsManager.shared.fetchDocument(type: documentType)
                isLoading = false
            }
        }
    }
}
