package com.nasrally.nasrally.views

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Badge
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.Person
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nasrally.nasrally.LegalLinks
import com.nasrally.nasrally.PersonInfo
import com.nasrally.nasrally.ProfanityFilter
import com.nasrally.nasrally.updateProfile
import com.nasrally.nasrally.updateTOS
import com.nasrally.nasrally.uploadProfileImage
import kotlinx.coroutines.launch

/**
 * Steps in user onboarding workflow.
 */
enum class OnboardingStep {
    TOS,
    ONBOARDING,
    ID_PROMPT,
    ID_UPLOAD
}

/**
 * Container composable coordinating onboarding workflow steps.
 *
 * @param person User profile data.
 * @param onComplete Callback invoked when onboarding flow finishes.
 */
@Composable
fun OnboardingFlowContainer(
    person: PersonInfo,
    onComplete: (PersonInfo) -> Unit
) {
    var step by remember { mutableStateOf(OnboardingStep.TOS) }
    var currentPerson by remember { mutableStateOf(person) }

    Box(modifier = Modifier.fillMaxSize().systemBarsPadding()) {
        when (step) {
            OnboardingStep.TOS -> {
                TOSView(person = currentPerson) {
                    currentPerson = currentPerson.copy(tos = true)
                    step = OnboardingStep.ONBOARDING
                }
            }
            OnboardingStep.ONBOARDING -> {
                OnboardingView(person = currentPerson) { updated ->
                    currentPerson = updated
                    step = OnboardingStep.ID_PROMPT
                }
            }
            OnboardingStep.ID_PROMPT -> {
                IDPromptView(
                    onProvideIDNow = {
                        step = OnboardingStep.ID_UPLOAD
                    },
                    onSkip = {
                        currentPerson = currentPerson.copy(tos = true)
                        onComplete(currentPerson)
                    }
                )
            }
            OnboardingStep.ID_UPLOAD -> {
                IDView(
                    person = currentPerson,
                    isOnboarding = true,
                    onComplete = {
                        currentPerson = currentPerson.copy(tos = true)
                        onComplete(currentPerson)
                    }
                )
            }
        }
    }
}

@Composable
fun TOSView(
    person: PersonInfo,
    onAccept: () -> Unit
) {
    var showDeclineAlert by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(
            text = "Terms of Service for NAS-Rally",
            fontSize = 24.sp,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(vertical = 12.dp),
            textAlign = TextAlign.Center
        )

        Box(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(vertical = 8.dp)
        ) {
            Text(
                text = """
                Welcome to the NAS-Rally App. By using this application, you confirm that you are at least 16 years old and agree to comply with these Terms of Service and our Privacy Policy. If you do not agree, please do not use the app.

                1. Zero-Tolerance Code of Conduct & UGC Policy
                NAS Rally maintains zero tolerance for objectionable content or abusive users. Harassment, hate speech, threats, discrimination, sexually explicit content, spam, or abusive behavior in chats or profiles will not be tolerated. Users can report offending messages or users and block abusive users immediately in-app. Administrators may remove content and suspend or terminate violating accounts without prior notice. Report abuse directly to ${LegalLinks.SUPPORT_EMAIL}.

                Respect the Road: Users must treat all roads, trails, and physical environments with respect. Do not engage in activities that cause unnecessary damage to public or private property, local infrastructure, or the natural environment.

                2. Compliance with Laws and Regulations
                Your safety and the safety of the public are paramount. When using the NAS-Rally App or participating in any associated activities:
                Follow the Law: You agree to strictly adhere to all applicable local, state, and federal laws, regulations, and ordinances.
                Traffic and Safety Rules: You are solely responsible for obeying all traffic laws, speed limits, and road signs. The NAS-Rally App is not an excuse to drive recklessly, unlawfully, or dangerously.

                3. Assumption of Risk and Liability
                Using the NAS-Rally App and participating in driving or rally activities carries inherent risks.
                Personal Responsibility: You assume all risks associated with your use of the app and your actions on the road.
                Disclaimer: The developers, administrators, and affiliates of the NAS-Rally App are not liable for any property damage, personal injury, traffic violations, legal consequences, or loss of life that may occur while using the app or participating in related events.

                4. Account Termination
                Administrators reserve the right to suspend or terminate any user account at any time, without prior notice, if a user violates these Terms of Service, acts dangerously on the road, or creates a toxic environment for other members.

                5. Modifications to Terms
                We reserve the right to update or modify these Terms of Service at any time. Continued use of the NAS-Rally App constitutes your acceptance of the revised terms.
                """.trimIndent(),
                style = MaterialTheme.typography.bodyMedium
            )
        }

        Spacer(modifier = Modifier.height(8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.Center
        ) {
            TextButton(onClick = { uriHandler.openUri(LegalLinks.PRIVACY_POLICY_URL) }) {
                Text("Read Privacy Policy", fontSize = 13.sp)
            }
        }

        Spacer(modifier = Modifier.height(8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            OutlinedButton(onClick = { showDeclineAlert = true }) {
                Text("Decline")
            }

            Button(onClick = {
                scope.launch {
                    updateTOS(person.id, true)
                    onAccept()
                }
            }) {
                Text("Accept")
            }
        }
    }

    if (showDeclineAlert) {
        AlertDialog(
            onDismissRequest = { showDeclineAlert = false },
            title = { Text("Terms of Service Required") },
            text = { Text("You must accept the Terms of Service in order to use the NAS Rally app.") },
            confirmButton = {
                Button(onClick = { showDeclineAlert = false }) {
                    Text("OK")
                }
            }
        )
    }
}

@Composable
fun OnboardingView(
    person: PersonInfo,
    onComplete: (PersonInfo) -> Unit
) {
    var firstNameInput by remember { mutableStateOf("") }
    var lastNameInput by remember { mutableStateOf("") }
    var phoneNumberInput by remember { mutableStateOf(person.phoneNumber) }
    var instaHandleInput by remember { mutableStateOf(person.instaHandle) }
    var carModelInput by remember { mutableStateOf(person.carModel) }
    var bioInput by remember { mutableStateOf(person.bio) }
    var profilePhotoBytes by remember { mutableStateOf<ByteArray?>(null) }
    var validationError by remember { mutableStateOf<String?>(null) }
    var isSaving by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()
    val pickPhoto = rememberImagePicker(source = ImageSource.GALLERY) { bytes ->
        profilePhotoBytes = bytes
    }

    LaunchedEffect(person) {
        val parts = person.name.split(" ", limit = 2)
        if (parts.isNotEmpty() && firstNameInput.isEmpty()) firstNameInput = parts[0]
        if (parts.size > 1 && lastNameInput.isEmpty()) lastNameInput = parts[1]
        if (phoneNumberInput.isEmpty()) phoneNumberInput = person.phoneNumber
        if (instaHandleInput.isEmpty()) instaHandleInput = person.instaHandle
        if (carModelInput.isEmpty()) carModelInput = person.carModel
        if (bioInput.isEmpty()) bioInput = person.bio
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(24.dp),
        horizontalAlignment = Alignment.Start
    ) {
        Text(
            text = "Onboarding",
            fontSize = 24.sp,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(vertical = 12.dp)
        )

        Text(
            text = "Here you will fill out some information about yourself",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )

        Spacer(modifier = Modifier.height(20.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            if (profilePhotoBytes != null) {
                AsyncImage(
                    byteArray = profilePhotoBytes,
                    contentDescription = "Selected profile photo",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.size(64.dp).clip(CircleShape)
                )
            } else {
                Icon(
                    imageVector = Icons.Default.Person,
                    contentDescription = null,
                    modifier = Modifier.size(64.dp),
                    tint = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
            OutlinedButton(onClick = { pickPhoto() }) {
                Text(if (profilePhotoBytes == null) "Add Profile Photo (Optional)" else "Change Photo")
            }
        }

        Spacer(modifier = Modifier.height(16.dp))

        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            OutlinedTextField(
                value = firstNameInput,
                onValueChange = { firstNameInput = it },
                label = { Text("First Name *") },
                modifier = Modifier.weight(1f),
                singleLine = true
            )
            OutlinedTextField(
                value = lastNameInput,
                onValueChange = { lastNameInput = it },
                label = { Text("Last Name *") },
                modifier = Modifier.weight(1f),
                singleLine = true
            )
        }

        Spacer(modifier = Modifier.height(12.dp))

        OutlinedTextField(
            value = phoneNumberInput,
            onValueChange = { phoneNumberInput = it },
            label = { Text("Phone Number (Optional)") },
            modifier = Modifier.fillMaxWidth(),
            singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone)
        )

        Spacer(modifier = Modifier.height(12.dp))

        OutlinedTextField(
            value = instaHandleInput,
            onValueChange = { instaHandleInput = it },
            label = { Text("Instagram Handle (Optional, No @)") },
            modifier = Modifier.fillMaxWidth(),
            singleLine = true
        )

        Spacer(modifier = Modifier.height(12.dp))

        OutlinedTextField(
            value = carModelInput,
            onValueChange = { carModelInput = it },
            label = { Text("Car Model (Optional)") },
            modifier = Modifier.fillMaxWidth(),
            singleLine = true
        )

        Spacer(modifier = Modifier.height(12.dp))

        OutlinedTextField(
            value = bioInput,
            onValueChange = { bioInput = it },
            label = { Text("Bio (Optional)") },
            modifier = Modifier.fillMaxWidth()
        )

        validationError?.let { err ->
            Spacer(modifier = Modifier.height(12.dp))
            Text(text = err, color = MaterialTheme.colorScheme.error, style = MaterialTheme.typography.bodySmall)
        }

        Spacer(modifier = Modifier.height(24.dp))

        Button(
            onClick = {
                val fullName = listOf(firstNameInput.trim(), lastNameInput.trim()).filter { it.isNotBlank() }.joinToString(" ").ifBlank { person.name }
                if (firstNameInput.isBlank() && person.name.isBlank()) {
                    validationError = "Please enter your first name."
                    return@Button
                }
                if (ProfanityFilter.containsObjectionableContent(fullName) ||
                    ProfanityFilter.containsObjectionableContent(bioInput) ||
                    ProfanityFilter.containsObjectionableContent(instaHandleInput) ||
                    ProfanityFilter.containsObjectionableContent(carModelInput)
                ) {
                    validationError = "Profile text contains objectionable content."
                    return@Button
                }
                validationError = null
                isSaving = true
                val updated = person.copy(
                    name = fullName,
                    phoneNumber = phoneNumberInput.trim(),
                    instaHandle = instaHandleInput.trim(),
                    carModel = carModelInput.trim(),
                    bio = bioInput.trim()
                )
                scope.launch {
                    try {
                        updateProfile(updated)
                        profilePhotoBytes?.let { bytes ->
                            uploadProfileImage(updated.id, bytes)
                        }
                        onComplete(updated)
                    } catch (e: Exception) {
                        validationError = e.message ?: "Failed to save profile."
                    } finally {
                        isSaving = false
                    }
                }
            },
            enabled = !isSaving,
            modifier = Modifier
                .fillMaxWidth()
                .height(50.dp)
        ) {
            Text(if (isSaving) "Saving..." else "Done", fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
fun IDPromptView(
    onProvideIDNow: () -> Unit,
    onSkip: () -> Unit
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(24.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        Icon(
            imageVector = Icons.Default.Badge,
            contentDescription = null,
            modifier = Modifier.size(70.dp),
            tint = MaterialTheme.colorScheme.primary
        )

        Spacer(modifier = Modifier.height(24.dp))

        Text(
            text = "Provide Your ID Card?",
            fontSize = 26.sp,
            fontWeight = FontWeight.Bold,
            textAlign = TextAlign.Center
        )

        Spacer(modifier = Modifier.height(12.dp))

        Text(
            text = "Would you like to provide your government-issued ID card right now?\n\nYou do not need to do this immediately, but you must verify your ID in order to participate in a rally.",
            style = MaterialTheme.typography.bodyLarge,
            textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant
        )

        Spacer(modifier = Modifier.height(48.dp))

        Button(
            onClick = onProvideIDNow,
            modifier = Modifier
                .fillMaxWidth()
                .height(50.dp)
        ) {
            Icon(imageVector = Icons.Default.CameraAlt, contentDescription = null)
            Spacer(modifier = Modifier.width(8.dp))
            Text("Provide ID Now", fontWeight = FontWeight.Bold)
        }

        Spacer(modifier = Modifier.height(12.dp))

        OutlinedButton(
            onClick = onSkip,
            modifier = Modifier
                .fillMaxWidth()
                .height(50.dp)
        ) {
            Text("Skip for Now", fontWeight = FontWeight.Bold)
        }
    }
}
