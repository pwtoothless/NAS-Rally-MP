//
//  Login-Signup.swift
//  NAS Rally
//

import SwiftUI

struct LoginView: View {
    @Binding var person: PersonInfo
    @State private var EmailInput = ""
    @State private var PassInput = ""
    @State private var loginErrorMessage = ""
    @State private var isLoggingIn = false
    @State private var showForgotPasswordAlert = false

    var body: some View {
        NavigationStack {
            VStack {
                Text("Login")
                    .font(.largeTitle)

                VStack {
                    CachedRallyLogoView(name: "NAS Rally")
                        .scaledToFit()
                        .frame(width: 300, height: 100)

                    TextField("Email", text: $EmailInput)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                    SecureField("Password", text: $PassInput)
                        .textFieldStyle(.roundedBorder)

                    if !loginErrorMessage.isEmpty {
                        Text(loginErrorMessage)
                            .foregroundStyle(.red)
                            .font(.callout)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 25)

                HStack {
                    Button(isLoggingIn ? "Logging In" : "Login") {
                        loginErrorMessage = ""
                        isLoggingIn = true

                        Task {
                            let result = await login(Email: EmailInput, Password: PassInput)

                            switch result {
                            case .success(let loggedInPerson):
                                person = loggedInPerson
                            case .failure(let message):
                                loginErrorMessage = message
                            }

                            isLoggingIn = false
                        }
                    }
                    .frame(width: 100, height: 75)
                    .disabled(isLoggingIn || EmailInput.isEmpty || PassInput.isEmpty)

                    Text("Or")
                    NavigationLink("Signup", destination: SignupView(person: $person))
                }

                Button("Forgot Password?") {
                    showForgotPasswordAlert = true
                }
                .font(.subheadline)
                .padding(.top, 4)

                HStack(spacing: 12) {
                    Link("Privacy Policy", destination: LegalLinks.privacyPolicyURL)
                    Text("•").foregroundStyle(.secondary)
                    Link("Terms of Service", destination: LegalLinks.termsOfServiceURL)
                }
                .font(.caption)
                .padding(.top, 12)

                Spacer()
            }
            #if DEBUG
            .overlay(alignment: .bottomTrailing) {
                Button("Test User") {
                    loadTestUser()
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
            #endif
            .alert("Reset Your Password", isPresented: $showForgotPasswordAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Password resets are handled by NAS Rally administrators after confirming your identity. Please contact a rally admin or email \(LegalLinks.supportEmail) for a temporary password, then change it in Settings.")
            }
        }
    }

    private func loadTestUser() {
        loginErrorMessage = ""
        isLoggingIn = false
        person = .testUser
    }
}

enum OnboardingStep {
    case signup
    case tos
    case onboarding
    case idPrompt
    case idUpload
}

struct SignupView: View {
    @Binding var person: PersonInfo
    @State private var NameInput = ""
    @State private var EmailInput = ""
    @State private var PassInput = ""
    @State private var ConfirmPassInput = ""
    @State private var showPasswordMismatch = false
    @State private var signupErrorMessage = ""
    @State private var isSigningUp = false
    @State private var signupStep: OnboardingStep = .signup
    @State private var currentPerson: PersonInfo? = nil

    private var personBinding: Binding<PersonInfo> {
        Binding(
            get: { currentPerson ?? person },
            set: { updated in currentPerson = updated }
        )
    }

    var body: some View {
        Group {
            switch signupStep {
            case .signup:
                signupForm
            case .tos:
                TOSView(person: personBinding) {
                    signupStep = .onboarding
                }
            case .onboarding:
                OnboardingView(person: personBinding) {
                    signupStep = .idPrompt
                }
            case .idPrompt:
                IDPromptView(
                    onProvideIDNow: {
                        signupStep = .idUpload
                    },
                    onSkip: {
                        finishOnboarding()
                    }
                )
            case .idUpload:
                IDView(person: personBinding, isOnboarding: true) {
                    finishOnboarding()
                }
            }
        }
    }

    private func finishOnboarding() {
        if let completed = currentPerson {
            person = completed
        }
    }

    private var signupForm: some View {
        VStack {
            Text("Signup")
                .font(.largeTitle)

            VStack {
                CachedRallyLogoView(name: "NAS Rally")
                    .scaledToFit()
                    .frame(width: 300, height: 100)

                TextField("Name", text: $NameInput)
                    .textFieldStyle(.roundedBorder)
                TextField("Email", text: $EmailInput)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .autocorrectionDisabled()
                SecureField("Password", text: $PassInput)
                    .textFieldStyle(.roundedBorder)
                SecureField("Confirm Password", text: $ConfirmPassInput)
                    .textFieldStyle(.roundedBorder)

                if showPasswordMismatch {
                    Text("Passwords do not match")
                        .foregroundStyle(.red)
                }

                if !signupErrorMessage.isEmpty {
                    Text(signupErrorMessage)
                        .foregroundStyle(.red)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 25)

            Button(isSigningUp ? "Signing Up" : "Signup") {
                if PassInput == ConfirmPassInput {
                    showPasswordMismatch = false
                    signupErrorMessage = ""
                    isSigningUp = true

                    Task {
                        let result = await signup(Name: NameInput, Email: EmailInput, Password: PassInput)

                        switch result {
                        case .success(let signedUpPerson):
                            currentPerson = signedUpPerson
                            signupStep = .tos
                        case .failure(let message):
                            signupErrorMessage = message
                        }

                        isSigningUp = false
                    }
                } else {
                    showPasswordMismatch = true
                    signupErrorMessage = ""
                }
            }
            .frame(width: 100, height: 75)
            .disabled(isSigningUp || NameInput.isEmpty || EmailInput.isEmpty || PassInput.isEmpty)

            HStack(spacing: 12) {
                Link("Privacy Policy", destination: LegalLinks.privacyPolicyURL)
                Text("•").foregroundStyle(.secondary)
                Link("Terms of Service", destination: LegalLinks.termsOfServiceURL)
            }
            .font(.caption)

            Spacer()
        }
    }
}
