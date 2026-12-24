package com.nasrally.nasrally.views

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PhotoCamera
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nasrally.nasrally.PersonInfo
import com.nasrally.nasrally.ProfanityFilter
import com.nasrally.nasrally.updateProfile
import com.nasrally.nasrally.uploadProfileImage
import kotlinx.coroutines.launch

/**
 * Displays and allows editing user profile information (name, bio, vehicle details, social handle, avatar).
 *
 * @param person User profile state.
 * @param onUpdatePerson Callback invoked when user updates profile details.
 */
@Composable
fun ProfileView(
    person: PersonInfo,
    onUpdatePerson: (PersonInfo) -> Unit
) {
    var editMode by remember { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var isUploadingPhoto by remember { mutableStateOf(false) }
    var statusMessage by remember { mutableStateOf<String?>(null) }
    var avatarRefreshTick by remember { mutableIntStateOf(0) }

    var nameInput by remember(person) { mutableStateOf(person.name) }
    var bioInput by remember(person) { mutableStateOf(person.bio) }
    var instaHandleInput by remember(person) { mutableStateOf(person.instaHandle) }
    var carModelInput by remember(person) { mutableStateOf(person.carModel) }
    var phoneNumberInput by remember(person) { mutableStateOf(person.phoneNumber) }

    val scope = rememberCoroutineScope()
    val pickPhoto = rememberImagePicker(source = ImageSource.GALLERY) { bytes ->
        isUploadingPhoto = true
        statusMessage = null
        scope.launch {
            val res = uploadProfileImage(person.id, bytes)
            isUploadingPhoto = false
            res.onSuccess {
                avatarRefreshTick++
                statusMessage = "Profile photo updated!"
            }.onFailure { err ->
                statusMessage = err.message ?: "Failed to upload photo."
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(16.dp)
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Text(
                text = "Profile",
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold
            )

            TextButton(
                onClick = {
                    if (editMode) {
                        if (ProfanityFilter.containsObjectionableContent(nameInput) ||
                            ProfanityFilter.containsObjectionableContent(bioInput) ||
                            ProfanityFilter.containsObjectionableContent(instaHandleInput) ||
                            ProfanityFilter.containsObjectionableContent(carModelInput)
                        ) {
                            statusMessage = "Profile text contains objectionable content."
                            return@TextButton
                        }
                        statusMessage = null
                        isSaving = true
                        val updated = person.copy(
                            name = nameInput.trim(),
                            bio = bioInput.trim(),
                            instaHandle = instaHandleInput.trim(),
                            carModel = carModelInput.trim(),
                            phoneNumber = phoneNumberInput.trim()
                        )
                        scope.launch {
                            try {
                                updateProfile(updated)
                                onUpdatePerson(updated)
                                editMode = false
                                statusMessage = "Profile saved!"
                            } catch (e: Exception) {
                                statusMessage = e.message ?: "Failed to update profile."
                            } finally {
                                isSaving = false
                            }
                        }
                    } else {
                        statusMessage = null
                        editMode = true
                    }
                },
                enabled = !isSaving && !person.isTestUser
            ) {
                if (isSaving) {
                    CircularProgressIndicator(modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text("Saving...")
                } else {
                    Text(if (editMode) "Save" else "Edit")
                }
            }
        }

        Spacer(modifier = Modifier.height(16.dp))

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(24.dp))
                .background(MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f))
                .padding(24.dp),
            horizontalAlignment = Alignment.CenterHorizontally
        ) {
            androidx.compose.runtime.key(avatarRefreshTick) {
                CachedProfileImage(
                    userId = person.id,
                    contentDescription = "Profile Picture",
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .size(100.dp)
                        .clip(CircleShape),
                    loading = {
                        CircularProgressIndicator(modifier = Modifier.size(36.dp))
                    },
                    error = {
                        Icon(
                            imageVector = Icons.Default.Person,
                            contentDescription = "Default Profile",
                            modifier = Modifier
                                .size(100.dp)
                                .clip(CircleShape),
                            tint = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                )
            }

            if (!person.isTestUser) {
                Spacer(modifier = Modifier.height(12.dp))
                OutlinedButton(
                    onClick = { pickPhoto() },
                    enabled = !isUploadingPhoto
                ) {
                    if (isUploadingPhoto) {
                        CircularProgressIndicator(modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("Uploading...")
                    } else {
                        Icon(Icons.Default.PhotoCamera, contentDescription = null, modifier = Modifier.size(18.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text("Change Photo")
                    }
                }
            }

            statusMessage?.let { msg ->
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                    text = msg,
                    style = MaterialTheme.typography.bodySmall,
                    color = if (msg.contains("fail", true) || msg.contains("objectionable", true))
                        MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary
                )
            }

            Spacer(modifier = Modifier.height(20.dp))

            if (editMode) {
                OutlinedTextField(
                    value = nameInput,
                    onValueChange = { nameInput = it },
                    label = { Text("Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Spacer(modifier = Modifier.height(12.dp))

                OutlinedTextField(
                    value = instaHandleInput,
                    onValueChange = { instaHandleInput = it },
                    label = { Text("Instagram Handle (No @)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Spacer(modifier = Modifier.height(12.dp))

                OutlinedTextField(
                    value = carModelInput,
                    onValueChange = { carModelInput = it },
                    label = { Text("Car Model") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )

                Spacer(modifier = Modifier.height(12.dp))

                OutlinedTextField(
                    value = phoneNumberInput,
                    onValueChange = { phoneNumberInput = it },
                    label = { Text("Phone Number") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    modifier = Modifier.fillMaxWidth()
                )

                Spacer(modifier = Modifier.height(12.dp))

                OutlinedTextField(
                    value = bioInput,
                    onValueChange = { bioInput = it },
                    label = { Text("Bio") },
                    modifier = Modifier.fillMaxWidth()
                )
            } else {
                Text(
                    text = person.name,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onSurface
                )

                if (person.instaHandle.isNotBlank()) {
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = "@${person.instaHandle}",
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Medium
                    )
                }

                if (person.carModel.isNotBlank()) {
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = person.carModel,
                        style = MaterialTheme.typography.bodyLarge
                    )
                }

                if (person.phoneNumber.isNotBlank()) {
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = person.phoneNumber,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }

                if (person.bio.isNotBlank()) {
                    Spacer(modifier = Modifier.height(12.dp))
                    Text(
                        text = person.bio,
                        style = MaterialTheme.typography.bodyLarge
                    )
                }
            }
        }
    }
}
