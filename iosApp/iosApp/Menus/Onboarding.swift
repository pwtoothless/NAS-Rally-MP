//
//  Onboarding.swift
//  NAS Rally
//

import SwiftUI
import PhotosUI

struct OnboardingView: View {
    @Binding var person: PersonInfo
    var onComplete: (() -> Void)? = nil

    @State private var bioInput: String = ""
    @State private var firstNameInput: String = ""
    @State private var lastNameInput: String = ""
    @State private var instaHandleInput: String = ""
    @State private var carModelInput: String = ""
    @State private var phoneNumberInput: String = ""
    @State private var imageSelection: PhotosPickerItem? = nil
    @State private var selectedPhotoData: Data? = nil
    @State private var validationError: String? = nil
    @State private var isSaving = false

    var fullName: String {
        "\(firstNameInput.trimmingCharacters(in: .whitespaces)) \(lastNameInput.trimmingCharacters(in: .whitespaces))"
            .trimmingCharacters(in: .whitespaces)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text("Onboarding")
                        .padding(.vertical, 10)
                        .bold()
                        .font(.title2)
                    Spacer()
                }

                Text("Tell the community a little about yourself.")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundColor(.secondary)

                HStack(spacing: 16) {
                    if let data = selectedPhotoData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 68, height: 68)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .resizable()
                            .foregroundStyle(.gray)
                            .frame(width: 68, height: 68)
                    }

                    PhotosPicker(selection: $imageSelection, matching: .images) {
                        Text(selectedPhotoData == nil ? "Add Profile Photo (Optional)" : "Change Photo")
                            .font(.subheadline)
                            .bold()
                    }
                    .buttonStyle(.bordered)
                    .onChange(of: imageSelection) { _, newItem in
                        Task {
                            if let data = try? await newItem?.loadTransferable(type: Data.self),
                               let uiImg = UIImage(data: data),
                               let compressed = uiImg.resizedAndCompressedJPEGData() {
                                selectedPhotoData = compressed
                            }
                        }
                    }

                    Spacer()
                }
                .padding(.vertical, 4)

                HStack {
                    TextField("First Name *", text: $firstNameInput)
                        .textFieldStyle(.roundedBorder)
                    TextField("Last Name *", text: $lastNameInput)
                        .textFieldStyle(.roundedBorder)
                }

                TextField("Phone Number (Optional)", text: $phoneNumberInput)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.phonePad)

                TextField("Instagram Handle (Optional, No @)", text: $instaHandleInput)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                TextField("Car Model (Optional)", text: $carModelInput)
                    .textFieldStyle(.roundedBorder)

                TextField("Bio (Optional)", text: $bioInput)
                    .textFieldStyle(.roundedBorder)

                if let err = validationError {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button(action: saveAndContinue) {
                    Text(isSaving ? "Saving..." : "Done")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(person.themeColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .disabled(isSaving)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
            .padding(.horizontal, 16)
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            let nameParts = person.name.split(separator: " ", maxSplits: 1).map(String.init)
            if nameParts.count >= 1 && firstNameInput.isEmpty {
                firstNameInput = nameParts[0]
            }
            if nameParts.count >= 2 && lastNameInput.isEmpty {
                lastNameInput = nameParts[1]
            }
            if phoneNumberInput.isEmpty { phoneNumberInput = person.phoneNumber }
            if instaHandleInput.isEmpty { instaHandleInput = person.instaHandle }
            if carModelInput.isEmpty { carModelInput = person.carModel }
            if bioInput.isEmpty { bioInput = person.bio }
        }
    }

    private func saveAndContinue() {
        let updatedName = fullName.isEmpty ? person.name : fullName
        if firstNameInput.trimmingCharacters(in: .whitespaces).isEmpty && person.name.isEmpty {
            validationError = "Please enter your first name."
            return
        }
        if ProfanityFilter.containsObjectionableContent(updatedName) ||
            ProfanityFilter.containsObjectionableContent(bioInput) ||
            ProfanityFilter.containsObjectionableContent(instaHandleInput) ||
            ProfanityFilter.containsObjectionableContent(carModelInput) {
            validationError = "Profile text contains objectionable content."
            return
        }

        validationError = nil
        isSaving = true

        var updated = person
        updated.name = updatedName
        updated.phoneNumber = phoneNumberInput.trimmingCharacters(in: .whitespaces)
        updated.instaHandle = instaHandleInput.trimmingCharacters(in: .whitespaces)
        updated.carModel = carModelInput.trimmingCharacters(in: .whitespaces)
        updated.bio = bioInput.trimmingCharacters(in: .whitespaces)

        Task {
            do {
                try await updateProfile(person: updated)
                if let photoData = selectedPhotoData {
                    try? await uploadProfileImage(for: updated.id, data: photoData)
                }
                await MainActor.run {
                    person = updated
                    isSaving = false
                    onComplete?()
                }
            } catch {
                await MainActor.run {
                    validationError = error.localizedDescription
                    isSaving = false
                }
            }
        }
    }
}

struct TOSView: View {
    @Binding var person: PersonInfo
    var onAccept: (() -> Void)? = nil

    @State private var showDeclineAlert = false
    @State private var showPrivacySheet = false
    @State private var tosDocument: LegalDocument? = nil
    @State private var privacyDocument: LegalDocument? = nil
    @State private var isLoadingTos = true

    var body: some View {
        VStack {
            Text("Terms of Service for NAS-Rally")
                .font(.largeTitle)
                .bold()
                .padding(.top, 10)

            if isLoadingTos {
                Spacer()
                ProgressView("Loading Terms of Service...")
                Spacer()
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    Text(
                        LegalDocumentsManager.formatMarkdownForDisplay(
                            tosDocument?.markdown ?? LegalDocumentsManager.defaultTermsMarkdown
                        )
                    )
                    .font(.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                }
            }

            HStack(spacing: 16) {
                Button("Read Privacy Policy") {
                    showPrivacySheet = true
                }
                .font(.subheadline)

                Link("Web Link", destination: LegalLinks.privacyPolicyURL)
                    .font(.subheadline)
            }
            .padding(.top, 6)

            HStack {
                Button("Decline") {
                    showDeclineAlert = true
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Accept") {
                    person.tos = true
                    LegalDocumentsManager.shared.accept(
                        userId: person.id,
                        tosDocument: tosDocument,
                        privacyDocument: privacyDocument
                    )
                    Task {
                        await updateTOS(personID: person.id, tos: true)
                    }
                    onAccept?()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isLoadingTos)
            }
            .padding(.top, 12)
        }
        .padding()
        .navigationBarBackButtonHidden(true)
        .task {
            async let tosTask = LegalDocumentsManager.shared.fetchDocument(type: .termsOfService)
            async let privacyTask = LegalDocumentsManager.shared.fetchDocument(type: .privacyPolicy)
            let (tos, privacy) = await (tosTask, privacyTask)
            self.tosDocument = tos
            self.privacyDocument = privacy
            self.isLoadingTos = false
        }
        .sheet(isPresented: $showPrivacySheet) {
            LegalDocumentViewerSheet(documentType: .privacyPolicy)
        }
        .alert("Terms of Service Required", isPresented: $showDeclineAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("You must accept the Terms of Service in order to use the NAS Rally app.")
        }
    }
}

struct IDPromptView: View {
    var themeColor: Color = .blue
    var onProvideIDNow: () -> Void
    var onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "doc.badge.gearshape")
                .font(.system(size: 70))
                .foregroundColor(themeColor)

            Text("Provide Your ID Card?")
                .font(.title)
                .bold()
                .multilineTextAlignment(.center)

            Text("Would you like to provide your government-issued ID card right now?\n\nYou do not need to do this immediately, but you must verify your ID in order to participate in a rally.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Spacer()

            VStack(spacing: 12) {
                Button(action: onProvideIDNow) {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text("Provide ID Now")
                    }
                    .bold()
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(themeColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }

                Button(action: onSkip) {
                    Text("Skip for Now")
                        .bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.primary.opacity(0.08))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .padding()
        .navigationBarBackButtonHidden(true)
    }
}
