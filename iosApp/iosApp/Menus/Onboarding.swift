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

    var body: some View {
        VStack {
            Text("Terms of Service for NAS-Rally")
                .font(.largeTitle)
                .bold()
                .padding(.top, 10)

            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 20) {
                    Text("""
                         Welcome to the NAS-Rally App. By using this application, you confirm that you are at least 16 years old and agree to comply with these Terms of Service and our Privacy Policy. If you do not agree to these terms, please do not use the app.
                         \n\n1. Zero-Tolerance Code of Conduct & UGC Policy\nNAS Rally maintains zero tolerance for objectionable content or abusive users. Harassment, hate speech, threats, discrimination, sexually explicit content, spam, or abusive behavior in chats or profiles will not be tolerated. Users can report offending messages or users and block abusive users immediately in-app. Administrators may remove content and suspend or terminate violating accounts without prior notice. Report abuse directly to \(LegalLinks.supportEmail).
                         \n\nRespect the Road: Users must treat all roads, trails, and physical environments with respect. Do not engage in activities that cause unnecessary damage to public or private property, local infrastructure, or the natural environment.
                         \n\n2. Compliance with Laws and Regulations\nYour safety and the safety of the public are paramount. When using the NAS-Rally App or participating in any associated activities:\n\nFollow the Law: You agree to strictly adhere to all applicable local, state, and federal laws, regulations, and ordinances.\n\nTraffic and Safety Rules: You are solely responsible for obeying all traffic laws, speed limits, and road signs. The NAS-Rally App is not an excuse to drive recklessly, unlawfully, or dangerously.
                         \n\n3. Assumption of Risk and Liability\nUsing the NAS-Rally App and participating in driving or rally activities carries inherent risks.\n\nPersonal Responsibility: You assume all risks associated with your use of the app and your actions on the road.\n\nDisclaimer: The developers, administrators, and affiliates of the NAS-Rally App are not liable for any property damage, personal injury, traffic violations, legal consequences, or loss of life that may occur while using the app or participating in related events.
                         \n\n4. Account Termination\nAdministrators reserve the right to suspend or terminate any user account at any time, without prior notice, if a user violates these Terms of Service, acts dangerously on the road, or creates a toxic environment for other members.
                         \n\n5. Modifications to Terms\nWe reserve the right to update or modify these Terms of Service at any time. Continued use of the NAS-Rally App constitutes your acceptance of the revised terms.
                         """)
                }
                .padding(.horizontal, 8)
            }

            Link("Read Privacy Policy", destination: LegalLinks.privacyPolicyURL)
                .font(.subheadline)
                .padding(.top, 6)

            HStack {
                Button("Decline") {
                    showDeclineAlert = true
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Accept") {
                    person.tos = true
                    Task {
                        await updateTOS(personID: person.id, tos: true)
                    }
                    onAccept?()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 12)
        }
        .padding()
        .navigationBarBackButtonHidden(true)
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
