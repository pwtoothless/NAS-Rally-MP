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
import androidx.compose.material3.CircularProgressIndicator
import com.nasrally.nasrally.LegalDocument
import com.nasrally.nasrally.LegalDocumentType
import com.nasrally.nasrally.LegalDocumentsManager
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
    var showPrivacyViewer by remember { mutableStateOf(false) }
    var tosDocument by remember { mutableStateOf<LegalDocument?>(null) }
    var privacyDocument by remember { mutableStateOf<LegalDocument?>(null) }
    var isLoadingTos by remember { mutableStateOf(true) }
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current

    LaunchedEffect(Unit) {
        isLoadingTos = true
        tosDocument = LegalDocumentsManager.fetchDocument(LegalDocumentType.TERMS_OF_SERVICE)
        privacyDocument = LegalDocumentsManager.fetchDocument(LegalDocumentType.PRIVACY_POLICY)
        isLoadingTos = false
    }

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
                .padding(vertical = 8.dp),
            contentAlignment = if (isLoadingTos) Alignment.Center else Alignment.TopStart
        ) {
            if (isLoadingTos) {
                CircularProgressIndicator()
            } else {
                Text(
                    text = LegalDocumentsManager.formatMarkdownForDisplay(
                        tosDocument?.markdown ?: LegalDocumentsManager.defaultTermsMarkdown
                    ),
                    style = MaterialTheme.typography.bodyMedium
                )
            }
        }

        Spacer(modifier = Modifier.height(8.dp))

        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.Center
        ) {
            TextButton(onClick = { showPrivacyViewer = true }) {
                Text("Read Privacy Policy", fontSize = 13.sp)
            }
            TextButton(onClick = { uriHandler.openUri(LegalLinks.PRIVACY_POLICY_URL) }) {
                Text("Web Link", fontSize = 13.sp)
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

            Button(
                enabled = !isLoadingTos,
                onClick = {
                    scope.launch {
                        updateTOS(person.id, true)
                        LegalDocumentsManager.acceptAll(
                            userId = person.id,
                            tosDocument = tosDocument,
                            privacyDocument = privacyDocument
                        )
                        onAccept()
                    }
                }
            ) {
                Text("Accept")
            }
        }
    }

    if (showPrivacyViewer) {
        LegalDocumentViewerDialog(
            documentType = LegalDocumentType.PRIVACY_POLICY,
            onDismiss = { showPrivacyViewer = false }
        )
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
