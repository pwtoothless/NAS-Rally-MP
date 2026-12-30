package com.nasrally.nasrally.views

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Policy
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.nasrally.nasrally.LegalDocument
import com.nasrally.nasrally.LegalDocumentType
import com.nasrally.nasrally.LegalDocumentsManager
import com.nasrally.nasrally.LegalLinks
import com.nasrally.nasrally.PendingLegalUpdates

/**
 * Prominent banner displayed when Terms of Service or Privacy Policy has been updated
 * in the public `legal` storage bucket since the user last accepted.
 */
@Composable
fun LegalUpdateBanner(
    pendingUpdates: PendingLegalUpdates,
    onReviewClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    Surface(
        modifier = modifier
            .fillMaxWidth()
            .clickable(onClick = onReviewClick),
        color = MaterialTheme.colorScheme.tertiaryContainer,
        tonalElevation = 4.dp,
        shadowElevation = 2.dp
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Icon(
                imageVector = Icons.Default.Policy,
                contentDescription = "Policy Update",
                tint = MaterialTheme.colorScheme.onTertiaryContainer,
                modifier = Modifier.size(22.dp)
            )
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = "Policy Update Required",
                    style = MaterialTheme.typography.labelLarge,
                    fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onTertiaryContainer
                )
                Text(
                    text = pendingUpdates.summaryLabel,
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onTertiaryContainer.copy(alpha = 0.9f)
                )
            }
            Spacer(modifier = Modifier.width(8.dp))
            TextButton(onClick = onReviewClick) {
                Text(
                    text = "Review",
                    fontWeight = FontWeight.Bold,
                    color = MaterialTheme.colorScheme.onTertiaryContainer
                )
            }
        }
    }
}

/**
 * Modal dialog presenting updated Terms of Service and/or Privacy Policy documents
 * with Agree and Deny actions. Denying prompts confirmation and logs the user out.
 */
@Composable
fun LegalPolicyReviewDialog(
    pendingUpdates: PendingLegalUpdates,
    onAgree: () -> Unit,
    onDeny: () -> Unit,
    onDismiss: () -> Unit
) {
    val updatedDocs = remember(pendingUpdates) {
        buildList {
            pendingUpdates.tosDocument?.let { add(it) }
            pendingUpdates.privacyDocument?.let { add(it) }
        }
    }
    var selectedTab by remember { mutableStateOf(0) }
    var showDenyConfirm by remember { mutableStateOf(false) }

    if (showDenyConfirm) {
        AlertDialog(
            onDismissRequest = { showDenyConfirm = false },
            title = { Text("Decline Updated Policies?") },
            text = {
                Text("You must agree to the updated Terms of Service and Privacy Policy to continue using NAS Rally. Declining will sign you out.")
            },
            confirmButton = {
                Button(onClick = {
                    showDenyConfirm = false
                    onDeny()
                }) {
                    Text("Sign Out")
                }
            },
            dismissButton = {
                TextButton(onClick = { showDenyConfirm = false }) {
                    Text("Back to Review")
                }
            }
        )
        return
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Text(
                text = "Updated Legal Policies",
                fontWeight = FontWeight.Bold
            )
        },
        text = {
            Column(modifier = Modifier.fillMaxWidth()) {
                if (updatedDocs.size > 1) {
                    TabRow(selectedTabIndex = selectedTab.coerceIn(0, updatedDocs.lastIndex)) {
                        updatedDocs.forEachIndexed { index, doc ->
                            Tab(
                                selected = selectedTab == index,
                                onClick = { selectedTab = index },
                                text = { Text(doc.type.displayTitle, fontSize = 13.sp) }
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(12.dp))
                } else if (updatedDocs.isNotEmpty()) {
                    Text(
                        text = "Please review the updated ${updatedDocs.first().type.displayTitle}:",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(bottom = 8.dp)
                    )
                }

                val activeDoc = updatedDocs.getOrNull(selectedTab.coerceIn(0, (updatedDocs.size - 1).coerceAtLeast(0)))
                if (activeDoc != null) {
                    Surface(
                        shape = RoundedCornerShape(12.dp),
                        color = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.5f),
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = 180.dp, max = 380.dp)
                    ) {
                        Box(
                            modifier = Modifier
                                .verticalScroll(rememberScrollState())
                                .padding(12.dp)
                        ) {
                            Text(
                                text = LegalDocumentsManager.formatMarkdownForDisplay(activeDoc.markdown),
                                style = MaterialTheme.typography.bodyMedium
                            )
                        }
                    }
                }
            }
        },
        confirmButton = {
            Button(onClick = onAgree) {
                Text("Agree")
            }
        },
        dismissButton = {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(onClick = { showDenyConfirm = true }) {
                    Text("Deny")
                }
            }
        }
    )
}

/**
 * In-app modal viewer for reading the live Terms of Service or Privacy Policy markdown
 * fetched from the public read-only `legal` storage bucket.
 */
@Composable
fun LegalDocumentViewerDialog(
    documentType: LegalDocumentType,
    onDismiss: () -> Unit
) {
    var document by remember { mutableStateOf<LegalDocument?>(null) }
    var isLoading by remember { mutableStateOf(true) }
    val uriHandler = LocalUriHandler.current

    LaunchedEffect(documentType) {
        isLoading = true
        document = LegalDocumentsManager.fetchDocument(documentType)
        isLoading = false
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = {
            Text(
                text = documentType.displayTitle,
                fontWeight = FontWeight.Bold
            )
        },
        text = {
            if (isLoading) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(180.dp),
                    contentAlignment = Alignment.Center
                ) {
                    CircularProgressIndicator()
                }
            } else {
                Column(modifier = Modifier.fillMaxWidth()) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .heightIn(min = 160.dp, max = 380.dp)
                            .verticalScroll(rememberScrollState())
                    ) {
                        Text(
                            text = LegalDocumentsManager.formatMarkdownForDisplay(
                                document?.markdown ?: ""
                            ),
                            style = MaterialTheme.typography.bodyMedium
                        )
                    }
                    Spacer(modifier = Modifier.height(8.dp))
                    val webUrl = when (documentType) {
                        LegalDocumentType.TERMS_OF_SERVICE -> LegalLinks.TERMS_OF_SERVICE_URL
                        LegalDocumentType.PRIVACY_POLICY -> LegalLinks.PRIVACY_POLICY_URL
                    }
                    TextButton(onClick = { uriHandler.openUri(webUrl) }) {
                        Text("Open Web Version")
                    }
                }
            }
        },
        confirmButton = {
            Button(onClick = onDismiss) {
                Text("Close")
            }
        }
    )
}
