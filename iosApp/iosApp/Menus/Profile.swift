//
//  Profile.swift
//  NAS Rally
//

import SwiftUI
import PhotosUI

struct ProfileView: View {
    @Binding var person: PersonInfo
    @State private var editMode: Bool = false
    @State private var bioInput: String = ""
    @State private var nameInput: String = ""
    @State private var instaHandleInput: String = ""
    @State private var carModelInput: String = ""
    @State private var phoneNumberInput: String = ""
    @State private var imageSelection: PhotosPickerItem? = nil
    @State private var isSaving: Bool = false
    @State private var isUploadingPhoto: Bool = false
    @State private var statusMessage: String? = nil
    @State private var profileImageData: Data? = nil

    var body: some View {
        ScrollView {
            VStack {
                HStack {
                    Text("Profile")
                        .font(.title2)
                        .bold()
                    Spacer()
                    if !person.isTestUser {
                        Button(editMode ? (isSaving ? "Saving..." : "Save") : "Edit") {
                            if editMode {
                                saveProfileChanges()
                            } else {
                                statusMessage = nil
                                editMode = true
                            }
                        }
                        .disabled(isSaving)
                    }
                }
                .padding()

                VStack(spacing: 18) {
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

                    if !person.isTestUser {
                        PhotosPicker(selection: $imageSelection, matching: .images) {
                            Label(isUploadingPhoto ? "Uploading..." : "Change Photo", systemImage: "camera.fill")
                                .font(.subheadline)
                                .bold()
                        }
                        .buttonStyle(.bordered)
                        .disabled(isUploadingPhoto)
                        .onChange(of: imageSelection) { _, newItem in
                            guard let newItem else { return }
                            isUploadingPhoto = true
                            statusMessage = nil
                            Task {
                                do {
                                    if let data = try await newItem.loadTransferable(type: Data.self),
                                       let uiImg = UIImage(data: data),
                                       let compressed = uiImg.resizedAndCompressedJPEGData() {
                                        try await uploadProfileImage(for: person.id, data: compressed)
                                        await MainActor.run {
                                            self.profileImageData = compressed
                                            self.statusMessage = "Profile photo updated!"
                                        }
                                    }
                                } catch {
                                    await MainActor.run {
                                        self.statusMessage = "Failed to upload photo: \(error.localizedDescription)"
                                    }
                                }
                                await MainActor.run {
                                    self.isUploadingPhoto = false
                                }
                            }
                        }
                    }

                    if let msg = statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundColor(msg.localizedCaseInsensitiveContains("fail") || msg.localizedCaseInsensitiveContains("objectionable") ? .red : person.themeColor)
                            .multilineTextAlignment(.center)
                    }

                    if editMode {
                        TextField("Name", text: $nameInput)
                            .textFieldStyle(.roundedBorder)
                        TextField("Instagram Handle (No @)", text: $instaHandleInput)
                            .textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField("Car Model", text: $carModelInput)
                            .textFieldStyle(.roundedBorder)
                        TextField("Phone Number", text: $phoneNumberInput)
                            .textFieldStyle(.roundedBorder)
                            .keyboardType(.phonePad)
                        TextField("Bio", text: $bioInput)
                            .textFieldStyle(.roundedBorder)
                    } else {
                        Text(person.name).font(.title)

                        if !person.instaHandle.isEmpty {
                            Text("@\(person.instaHandle)")
                                .foregroundColor(person.themeColor)
                        }
                        if !person.carModel.isEmpty {
                            Text(person.carModel)
                        }
                        if !person.phoneNumber.isEmpty {
                            Text(person.phoneNumber)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        if !person.bio.isEmpty {
                            Text(person.bio)
                        }
                    }
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 24).fill(.ultraThinMaterial))
                .padding(.horizontal)
            }
        }
        .onAppear {
            syncInputs()
        }
        .onChange(of: person.name) {
            syncInputs()
        }
        .task {
            guard !person.isTestUser else { return }
            self.profileImageData = await getCachedProfileImageData(for: person.id)
        }
    }

    private func saveProfileChanges() {
        if ProfanityFilter.containsObjectionableContent(nameInput) ||
            ProfanityFilter.containsObjectionableContent(bioInput) ||
            ProfanityFilter.containsObjectionableContent(instaHandleInput) ||
            ProfanityFilter.containsObjectionableContent(carModelInput) {
            statusMessage = "Profile text contains objectionable content."
            return
        }

        statusMessage = nil
        isSaving = true

        var updatedPerson = person
        updatedPerson.name = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedPerson.bio = bioInput.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedPerson.instaHandle = instaHandleInput.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedPerson.carModel = carModelInput.trimmingCharacters(in: .whitespacesAndNewlines)
        updatedPerson.phoneNumber = phoneNumberInput.trimmingCharacters(in: .whitespacesAndNewlines)

        Task {
            do {
                try await updateProfile(person: updatedPerson)
                await MainActor.run {
                    person = updatedPerson
                    editMode = false
                    statusMessage = "Profile saved!"
                    isSaving = false
                }
            } catch {
                await MainActor.run {
                    statusMessage = error.localizedDescription
                    isSaving = false
                }
            }
        }
    }

    private func syncInputs() {
        nameInput = person.name
        bioInput = person.bio
        instaHandleInput = person.instaHandle
        carModelInput = person.carModel
        phoneNumberInput = person.phoneNumber
    }
}
