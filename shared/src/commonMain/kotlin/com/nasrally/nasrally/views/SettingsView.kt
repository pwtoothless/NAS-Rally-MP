package com.nasrally.nasrally.views

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.AutoAwesome
import androidx.compose.material.icons.filled.Block
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.Palette
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PersonPin
import androidx.compose.material.icons.filled.PrivacyTip
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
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
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nasrally.nasrally.LegalLinks
import com.nasrally.nasrally.PersonInfo
import com.nasrally.nasrally.changePassword
import com.nasrally.nasrally.deleteUserAccount
import com.nasrally.nasrally.fetchBlockedProfiles
import com.nasrally.nasrally.logout
import com.nasrally.nasrally.unblockUser
import com.nasrally.nasrally.updateAISummariesEnabled
import com.nasrally.nasrally.updateTheme
import kotlinx.coroutines.launch

sealed class SettingsSubScreen {
    object Main : SettingsSubScreen()
    object Profile : SettingsSubScreen()
    object ID : SettingsSubScreen()
}

/**
 * User application settings screen supporting theme customization, profile editing, ID uploads,
 * password updates, AI summary opt-out, blocked user management, legal links, logout, and account deletion.
 *
 * @param person Current user profile.
 * @param onUpdatePerson Callback invoked when user profile is updated.
 * @param onLogout Callback invoked when user logs out.
 */
@Composable
fun SettingsView(
    person: PersonInfo,
    onUpdatePerson: (PersonInfo) -> Unit,
    onLogout: () -> Unit
) {
    var subScreen by remember { mutableStateOf<SettingsSubScreen>(SettingsSubScreen.Main) }
    var themeMenuExpanded by remember { mutableStateOf(false) }
    var showChangePasswordDialog by remember { mutableStateOf(false) }
    var showBlockedUsersDialog by remember { mutableStateOf(false) }
    var showSelfDeleteConfirmStep1 by remember { mutableStateOf(false) }
    var showSelfDeleteConfirmStep2 by remember { mutableStateOf(false) }
    val themes = listOf("Auto", "Blue", "Red")
    val scope = rememberCoroutineScope()
    val uriHandler = LocalUriHandler.current

    Box(modifier = Modifier.fillMaxSize()) {
        when (subScreen) {
            is SettingsSubScreen.Profile -> {
                Column(modifier = Modifier.fillMaxSize()) {
                    IconButton(
                        onClick = { subScreen = SettingsSubScreen.Main },
                        modifier = Modifier.padding(8.dp)
                    ) {
                        Icon(imageVector = Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                    }
                    ProfileView(person = person, onUpdatePerson = onUpdatePerson)
                }
            }
            is SettingsSubScreen.ID -> {
                Column(modifier = Modifier.fillMaxSize()) {
                    IconButton(
                        onClick = { subScreen = SettingsSubScreen.Main },
                        modifier = Modifier.padding(8.dp)
                    ) {
                        Icon(imageVector = Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back")
                    }
                    IDView(person = person)
                }
            }
            is SettingsSubScreen.Main -> {
                Column(
                    modifier = Modifier
                        .fillMaxSize()
                        .verticalScroll(rememberScrollState())
                        .padding(16.dp)
                ) {
                    Text(
                        text = "Settings",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        modifier = Modifier.padding(bottom = 16.dp)
                    )

                    Card(
                        modifier = Modifier.fillMaxWidth(),
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)
                        )
                    ) {
                        Column {
                            SettingsRow(
                                icon = Icons.Default.Person,
                                title = "Profile",
                                onClick = { subScreen = SettingsSubScreen.Profile }
                            )

                            HorizontalDivider()

                            Box {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable { themeMenuExpanded = true }
                                        .padding(16.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(
                                        imageVector = Icons.Default.Palette,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.primary
                                    )
                                    Spacer(modifier = Modifier.width(16.dp))
                                    Text(
                                        text = "Theme: ${person.theme}",
                                        style = MaterialTheme.typography.bodyLarge,
                                        fontWeight = FontWeight.Medium,
                                        modifier = Modifier.weight(1f)
                                    )
                                    Icon(
                                        imageVector = Icons.Default.ChevronRight,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.onSurfaceVariant
                                    )
                                }

                                DropdownMenu(
                                    expanded = themeMenuExpanded,
                                    onDismissRequest = { themeMenuExpanded = false }
                                ) {
                                    themes.forEach { themeName ->
                                        DropdownMenuItem(
                                            text = { Text(themeName) },
                                            onClick = {
                                                themeMenuExpanded = false
                                                val updatedPerson = person.copy(theme = themeName)
                                                onUpdatePerson(updatedPerson)
                                                scope.launch {
                                                    updateTheme(updatedPerson.id, themeName)
                                                }
                                            }
                                        )
                                    }
                                }
                            }

                            HorizontalDivider()

                            SettingsRow(
                                icon = Icons.Default.PersonPin,
                                title = "ID Verification",
                                onClick = { subScreen = SettingsSubScreen.ID }
                            )

                            if (!person.isTestUser) {
                                HorizontalDivider()

                                SettingsRow(
                                    icon = Icons.Default.Lock,
                                    title = "Change Password",
                                    onClick = { showChangePasswordDialog = true }
                                )

                                HorizontalDivider()

                                SettingsRow(
                                    icon = Icons.Default.Block,
                                    title = "Blocked Users",
                                    onClick = { showBlockedUsersDialog = true }
                                )

                                HorizontalDivider()

                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(horizontal = 16.dp, vertical = 12.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Icon(
                                        imageVector = Icons.Default.AutoAwesome,
                                        contentDescription = null,
                                        tint = MaterialTheme.colorScheme.primary
                                    )
                                    Spacer(modifier = Modifier.width(16.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            text = "AI Summaries",
                                            style = MaterialTheme.typography.bodyLarge,
                                            fontWeight = FontWeight.Medium
                                        )
                                        Text(
                                            text = "Processed via OpenRouter",
                                            style = MaterialTheme.typography.bodySmall,
                                            color = MaterialTheme.colorScheme.onSurfaceVariant
                                        )
                                    }
                                    Switch(
                                        checked = person.aiSummariesEnabled,
                                        onCheckedChange = { enabled ->
                                            val updated = person.copy(aiSummariesEnabled = enabled)
                                            onUpdatePerson(updated)
                                            scope.launch {
                                                updateAISummariesEnabled(person.id, enabled)
                                            }
                                        }
                                    )
                                }
                            }
                        }
                    }

                    Spacer(modifier = Modifier.height(16.dp))

                    Card(
                        modifier = Modifier.fillMaxWidth(),
                        colors = CardDefaults.cardColors(
                            containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f)
                        )
                    ) {
                        Column {
                            SettingsRow(
                                icon = Icons.Default.PrivacyTip,
                                title = "Privacy Policy",
                                onClick = { uriHandler.openUri(LegalLinks.PRIVACY_POLICY_URL) }
                            )
                            HorizontalDivider()
                            SettingsRow(
                                icon = Icons.Default.Description,
                                title = "Terms of Service",
                                onClick = { uriHandler.openUri(LegalLinks.TERMS_OF_SERVICE_URL) }
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(24.dp))

                    OutlinedButton(
                        onClick = {
                            scope.launch {
                                logout()
                                onLogout()
                            }
                        },
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(50.dp)
                    ) {
                        Text("Logout", fontWeight = FontWeight.Bold, fontSize = 16.sp)
                    }

                    if (!person.isTestUser) {
                        Spacer(modifier = Modifier.height(24.dp))

                        Card(
                            colors = CardDefaults.cardColors(
                                containerColor = MaterialTheme.colorScheme.errorContainer.copy(alpha = 0.15f)
                            ),
                            border = BorderStroke(1.dp, MaterialTheme.colorScheme.error.copy(alpha = 0.3f)),
                            modifier = Modifier.fillMaxWidth()
                        ) {
                            Column(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(16.dp),
                                horizontalAlignment = Alignment.CenterHorizontally
                            ) {
                                Text(
                                    text = "Account Deletion",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = MaterialTheme.colorScheme.error
                                )
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = "Permanently delete your account, login credentials, profile data, and uploaded photos.",
                                    fontSize = 12.sp,
                                    color = MaterialTheme.colorScheme.onSurfaceVariant
                                )
                                Spacer(modifier = Modifier.height(12.dp))
                                Button(
                                    onClick = { showSelfDeleteConfirmStep1 = true },
                                    colors = ButtonDefaults.buttonColors(
                                        containerColor = MaterialTheme.colorScheme.error
                                    ),
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .height(44.dp)
                                ) {
                                    Text("Delete Account", fontWeight = FontWeight.Bold, fontSize = 15.sp)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showChangePasswordDialog) {
        ChangePasswordDialog(onDismiss = { showChangePasswordDialog = false })
    }

    if (showBlockedUsersDialog) {
        BlockedUsersDialog(
            currentUserId = person.id,
            onDismiss = { showBlockedUsersDialog = false }
        )
    }

    if (showSelfDeleteConfirmStep1) {
        AlertDialog(
            onDismissRequest = { showSelfDeleteConfirmStep1 = false },
            title = { Text("Delete Your Account?") },
            text = { Text("Are you sure you want to delete your account? This will permanently erase your login credentials, profile info, profile photo, and ID document.") },
            confirmButton = {
                Button(
                    onClick = {
                        showSelfDeleteConfirmStep1 = false
                        showSelfDeleteConfirmStep2 = true
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
                ) {
                    Text("Continue")
                }
            },
            dismissButton = {
                TextButton(onClick = { showSelfDeleteConfirmStep1 = false }) {
                    Text("Cancel")
                }
            }
        )
    }

    if (showSelfDeleteConfirmStep2) {
        AlertDialog(
            onDismissRequest = { showSelfDeleteConfirmStep2 = false },
            title = { Text("FINAL WARNING: Delete Account") },
            text = { Text("This action cannot be undone. Your account, login credentials, profile details, profile picture, and ID image will be permanently deleted. Only minimal signed waiver audit records (name & timestamp) are retained for legal liability compliance.") },
            confirmButton = {
                Button(
                    onClick = {
                        showSelfDeleteConfirmStep2 = false
                        scope.launch {
                            deleteUserAccount(person.id)
                            onLogout()
                        }
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
                ) {
                    Text("Confirm Delete Account")
                }
            },
            dismissButton = {
                TextButton(onClick = { showSelfDeleteConfirmStep2 = false }) {
                    Text("Cancel")
                }
            }
        )
    }
}

@Composable
private fun ChangePasswordDialog(onDismiss: () -> Unit) {
    var newPass by remember { mutableStateOf("") }
    var confirmPass by remember { mutableStateOf("") }
    var isSaving by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }
    val scope = rememberCoroutineScope()

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Change Password") },
        text = {
            Column {
                OutlinedTextField(
                    value = newPass,
                    onValueChange = { newPass = it },
                    label = { Text("New Password (min 6 chars)") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                Spacer(modifier = Modifier.height(8.dp))
                OutlinedTextField(
                    value = confirmPass,
                    onValueChange = { confirmPass = it },
                    label = { Text("Confirm New Password") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth()
                )
                message?.let { msg ->
                    Spacer(modifier = Modifier.height(8.dp))
                    Text(
                        text = msg,
                        style = MaterialTheme.typography.bodySmall,
                        color = if (msg.contains("updated", true)) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.error
                    )
                }
            }
        },
        confirmButton = {
            Button(
                onClick = {
                    if (newPass.length < 6) {
                        message = "Password must be at least 6 characters."
                        return@Button
                    }
                    if (newPass != confirmPass) {
                        message = "Passwords do not match."
                        return@Button
                    }
                    isSaving = true
                    message = null
                    scope.launch {
                        val err = changePassword(newPass)
                        isSaving = false
                        if (err == null) {
                            onDismiss()
                        } else {
                            message = err
                        }
                    }
                },
                enabled = !isSaving
            ) {
                Text(if (isSaving) "Saving..." else "Update")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel") }
        }
    )
}

@Composable
private fun BlockedUsersDialog(
    currentUserId: String,
    onDismiss: () -> Unit
) {
    var blockedUsers by remember { mutableStateOf<List<PersonInfo>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    val scope = rememberCoroutineScope()

    LaunchedEffect(currentUserId) {
        isLoading = true
        blockedUsers = fetchBlockedProfiles(currentUserId)
        isLoading = false
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Blocked Users") },
        text = {
            if (isLoading) {
                Text("Loading...")
            } else if (blockedUsers.isEmpty()) {
                Text("You haven't blocked anyone.")
            } else {
                LazyColumn(modifier = Modifier.height(220.dp)) {
                    items(blockedUsers, key = { it.id }) { blocked ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 6.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween
                        ) {
                            Text(blocked.name, fontWeight = FontWeight.Medium, modifier = Modifier.weight(1f))
                            TextButton(onClick = {
                                scope.launch {
                                    unblockUser(currentUserId, blocked.id).onSuccess {
                                        blockedUsers = blockedUsers.filter { it.id != blocked.id }
                                    }
                                }
                            }) {
                                Text("Unblock")
                            }
                        }
                    }
                }
            }
        },
        confirmButton = {
            Button(onClick = onDismiss) { Text("Done") }
        }
    )
}

@Composable
private fun SettingsRow(
    icon: ImageVector,
    title: String,
    onClick: () -> Unit
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClick = onClick)
            .padding(16.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.primary
        )
        Spacer(modifier = Modifier.width(16.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.bodyLarge,
            fontWeight = FontWeight.Medium,
            modifier = Modifier.weight(1f)
        )
        Icon(
            imageVector = Icons.Default.ChevronRight,
            contentDescription = null,
            tint = MaterialTheme.colorScheme.onSurfaceVariant
        )
    }
}
