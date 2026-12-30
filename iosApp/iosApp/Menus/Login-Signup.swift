//
//  Login-Signup.swift
//  NAS Rally
//

import SwiftUI

// MARK: - Auth Form Components

private enum AuthField: Hashable {
    case name
    case email
    case password
    case confirmPassword
}

/// Modern rounded input field used across the login and signup forms.
private struct AuthInputField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var isSecure: Bool = false
    var showText: Binding<Bool>? = nil
    var keyboardType: UIKeyboardType = .default
    var textContentType: UITextContentType? = nil
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}
    @FocusState.Binding var focusedField: AuthField?
    let field: AuthField

    private var isFocused: Bool {
        focusedField == field
    }

    private var isRevealed: Bool {
        showText?.wrappedValue ?? false
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isFocused ? Color.accentColor : Color.secondary)
                .frame(width: 20)

            Group {
                if isSecure && !isRevealed {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .focused($focusedField, equals: field)
            .keyboardType(keyboardType)
            .textContentType(textContentType)
            .textInputAutocapitalization(field == .name ? .words : .never)
            .autocorrectionDisabled(field != .name)
            .submitLabel(submitLabel)
            .onSubmit(onSubmit)
            .font(.body)

            if isSecure, let showText = showText {
                Button {
                    showText.wrappedValue.toggle()
                } label: {
                    Image(systemName: showText.wrappedValue ? "eye.slash" : "eye")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showText.wrappedValue ? "Hide password" : "Show password")
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(uiColor: .secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(
                    isFocused ? Color.accentColor.opacity(0.85) : Color.primary.opacity(0.08),
                    lineWidth: isFocused ? 1.5 : 1
                )
        )
        .animation(.easeInOut(duration: 0.15), value: isFocused)
    }
}

/// Inline error message displayed above a form's primary action.
private struct AuthErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.footnote)
            Text(message)
                .font(.footnote)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.red)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.red.opacity(0.1))
        )
    }
}

/// Primary filled call-to-action button with a loading state.
private struct AuthPrimaryButton: View {
    let title: String
    let loadingTitle: String
    let isLoading: Bool
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                }
                Text(isLoading ? loadingTitle : title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isEnabled ? Color.accentColor : Color(uiColor: .tertiarySystemFill))
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .animation(.easeInOut(duration: 0.2), value: isEnabled)
    }
}

/// Horizontal "or" divider between primary and secondary auth actions.
private struct AuthOrDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(height: 1)
            Text("or")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(height: 1)
        }
    }
}

/// Legal links footer shared by the auth screens.
private struct AuthLegalFooter: View {
    var body: some View {
        HStack(spacing: 8) {
            Link("Privacy Policy", destination: LegalLinks.privacyPolicyURL)
            Text("•")
                .foregroundStyle(.secondary)
            Link("Terms of Service", destination: LegalLinks.termsOfServiceURL)
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

/// Subtle branded background used behind the auth forms.
private struct AuthBackground: View {
    var body: some View {
        LinearGradient(
            colors: [
                Color.accentColor.opacity(0.14),
                Color(uiColor: .systemBackground)
            ],
            startPoint: .top,
            endPoint: .center
        )
        .ignoresSafeArea()
    }
}

// MARK: - Login

struct LoginView: View {
    @Binding var person: PersonInfo
    @State private var EmailInput = ""
    @State private var PassInput = ""
    @State private var loginErrorMessage = ""
    @State private var isLoggingIn = false
    @State private var showForgotPasswordAlert = false
    @State private var showPassword = false
    @FocusState private var focusedField: AuthField?

    private var isFormValid: Bool {
        !EmailInput.trimmingCharacters(in: .whitespaces).isEmpty && !PassInput.isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuthBackground()

                ScrollView {
                    VStack(spacing: 24) {
                        header

                        VStack(spacing: 14) {
                            AuthInputField(
                                icon: "envelope",
                                placeholder: "Email",
                                text: $EmailInput,
                                keyboardType: .emailAddress,
                                textContentType: .emailAddress,
                                submitLabel: .next,
                                onSubmit: { focusedField = .password },
                                focusedField: $focusedField,
                                field: .email
                            )

                            AuthInputField(
                                icon: "lock",
                                placeholder: "Password",
                                text: $PassInput,
                                isSecure: true,
                                showText: $showPassword,
                                textContentType: .password,
                                submitLabel: .go,
                                onSubmit: attemptLogin,
                                focusedField: $focusedField,
                                field: .password
                            )
                        }

                        if !loginErrorMessage.isEmpty {
                            AuthErrorBanner(message: loginErrorMessage)
                        }

                        AuthPrimaryButton(
                            title: "Sign In",
                            loadingTitle: "Signing In...",
                            isLoading: isLoggingIn,
                            isEnabled: isFormValid,
                            action: attemptLogin
                        )

                        AuthOrDivider()

                        NavigationLink(destination: SignupView(person: $person)) {
                            Text("Create an Account")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .foregroundStyle(Color.accentColor)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color.accentColor.opacity(0.08))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color.accentColor.opacity(0.5), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)

                        Button("Forgot Password?") {
                            showForgotPasswordAlert = true
                        }
                        .font(.subheadline.weight(.medium))
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)

                        AuthLegalFooter()
                            .padding(.top, 8)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 32)
                    .padding(.bottom, 24)
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        focusedField = nil
                    }
                }
            }
            .alert("Reset Your Password", isPresented: $showForgotPasswordAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Password resets are handled by NAS Rally administrators after confirming your identity. Please contact a rally admin or email \(LegalLinks.supportEmail) for a temporary password, then change it in Settings.")
            }
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image("NASRallyLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 240, height: 84)

            VStack(spacing: 6) {
                Text("Welcome Back")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.primary)

                Text("Sign in to continue to NAS Rally")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func attemptLogin() {
        guard isFormValid, !isLoggingIn else { return }
        focusedField = nil
        loginErrorMessage = ""
        isLoggingIn = true

        let email = EmailInput.trimmingCharacters(in: .whitespaces)

        Task {
            let result = await login(Email: email, Password: PassInput)

            switch result {
            case .success(let loggedInPerson):
                person = loggedInPerson
            case .failure(let message):
                loginErrorMessage = message
            }

            isLoggingIn = false
        }
    }
}

// MARK: - Signup

enum OnboardingStep {
    case signup
    case tos
    case onboarding
    case idPrompt
    case idUpload
}

struct SignupView: View {
    @Binding var person: PersonInfo
    @Environment(\.dismiss) private var dismiss
    @State private var NameInput = ""
    @State private var EmailInput = ""
    @State private var PassInput = ""
    @State private var ConfirmPassInput = ""
    @State private var showPasswordMismatch = false
    @State private var signupErrorMessage = ""
    @State private var isSigningUp = false
    @State private var signupStep: OnboardingStep = .signup
    @State private var currentPerson: PersonInfo? = nil
    @State private var showPassword = false
    @FocusState private var focusedField: AuthField?

    private var personBinding: Binding<PersonInfo> {
        Binding(
            get: { currentPerson ?? person },
            set: { updated in currentPerson = updated }
        )
    }

    private var isFormValid: Bool {
        !NameInput.trimmingCharacters(in: .whitespaces).isEmpty
            && !EmailInput.trimmingCharacters(in: .whitespaces).isEmpty
            && !PassInput.isEmpty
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
        ZStack {
            AuthBackground()

            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Image("NASRallyLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 240, height: 84)

                        VStack(spacing: 6) {
                            Text("Create Your Account")
                                .font(.system(size: 30, weight: .bold))
                                .foregroundStyle(.primary)

                            Text("Join the NAS Rally community")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }

                    VStack(spacing: 14) {
                        AuthInputField(
                            icon: "person",
                            placeholder: "Name",
                            text: $NameInput,
                            textContentType: .name,
                            submitLabel: .next,
                            onSubmit: { focusedField = .email },
                            focusedField: $focusedField,
                            field: .name
                        )

                        AuthInputField(
                            icon: "envelope",
                            placeholder: "Email",
                            text: $EmailInput,
                            keyboardType: .emailAddress,
                            textContentType: .emailAddress,
                            submitLabel: .next,
                            onSubmit: { focusedField = .password },
                            focusedField: $focusedField,
                            field: .email
                        )

                        AuthInputField(
                            icon: "lock",
                            placeholder: "Password",
                            text: $PassInput,
                            isSecure: true,
                            showText: $showPassword,
                            textContentType: .newPassword,
                            submitLabel: .next,
                            onSubmit: { focusedField = .confirmPassword },
                            focusedField: $focusedField,
                            field: .password
                        )

                        AuthInputField(
                            icon: "lock.shield",
                            placeholder: "Confirm Password",
                            text: $ConfirmPassInput,
                            isSecure: true,
                            showText: $showPassword,
                            textContentType: .newPassword,
                            submitLabel: .go,
                            onSubmit: attemptSignup,
                            focusedField: $focusedField,
                            field: .confirmPassword
                        )
                    }

                    if showPasswordMismatch {
                        AuthErrorBanner(message: "Passwords do not match")
                    }

                    if !signupErrorMessage.isEmpty {
                        AuthErrorBanner(message: signupErrorMessage)
                    }

                    AuthPrimaryButton(
                        title: "Sign Up",
                        loadingTitle: "Signing Up...",
                        isLoading: isSigningUp,
                        isEnabled: isFormValid,
                        action: attemptSignup
                    )

                    Button("Already have an account? Sign In") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.medium))
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.accentColor)

                    AuthLegalFooter()
                        .padding(.top, 8)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    focusedField = nil
                }
            }
        }
    }

    private func attemptSignup() {
        guard isFormValid, !isSigningUp else { return }
        focusedField = nil

        if PassInput == ConfirmPassInput {
            showPasswordMismatch = false
            signupErrorMessage = ""
            isSigningUp = true

            let name = NameInput.trimmingCharacters(in: .whitespaces)
            let email = EmailInput.trimmingCharacters(in: .whitespaces)

            Task {
                let result = await signup(Name: name, Email: email, Password: PassInput)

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
}
