package com.nasrally.nasrally.views

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.Block
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.DirectionsCar
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Person
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Badge
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import com.nasrally.nasrally.ActiveChatTracker
import com.nasrally.nasrally.ChatViewModel
import com.nasrally.nasrally.GroupRow
import com.nasrally.nasrally.Message
import com.nasrally.nasrally.NotificationManager
import com.nasrally.nasrally.PersonInfo
import com.nasrally.nasrally.ReadReceipt
import com.nasrally.nasrally.ReportInsertRow
import com.nasrally.nasrally.ReportReason
import com.nasrally.nasrally.blockUser
import com.nasrally.nasrally.fetchBlockedUserIds
import com.nasrally.nasrally.submitReport
import com.nasrally.nasrally.supabase
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import kotlinx.coroutines.launch

/**
 * Group chat list and message messaging interface.
 *
 * @param person Current user profile.
 */
@Composable
fun ChatView(person: PersonInfo) {
    var availableGroups by remember { mutableStateOf<List<GroupRow>>(emptyList()) }
    var selectedGroup by remember { mutableStateOf<GroupRow?>(null) }
    var blockedUserIds by remember { mutableStateOf<Set<String>>(emptySet()) }
    var isLoading by remember { mutableStateOf(false) }
    val unreadCounts by NotificationManager.unreadCounts.collectAsState()

    LaunchedEffect(person.id) {
        if (!person.isTestUser) {
            isLoading = true
            try {
                availableGroups = supabase.from("groups")
                    .select(Columns.raw("id, name, group_members!inner(user_id)")) {
                        filter {
                            eq("group_members.user_id", person.id)
                        }
                    }
                    .decodeList<GroupRow>()
                blockedUserIds = fetchBlockedUserIds(person.id)
            } catch (e: Exception) {
                println("Error loading groups: ${e.message}")
            } finally {
                isLoading = false
            }
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        if (selectedGroup != null) {
            val group = selectedGroup!!
            val scope = rememberCoroutineScope()
            val viewModel = remember(group.id) { ChatViewModel(group.id, scope) }

            DisposableEffect(group.id) {
                onDispose {
                    viewModel.dispose()
                }
            }

            MessageThreadView(
                groupName = group.name ?: "Chat",
                person = person,
                viewModel = viewModel,
                blockedUserIds = blockedUserIds,
                onBlockUser = { blockedId ->
                    blockedUserIds = blockedUserIds + blockedId
                },
                onBack = { selectedGroup = null }
            )
        } else {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(16.dp)
            ) {
                Text(
                    text = "Chat",
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(bottom = 12.dp)
                )

                if (isLoading) {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator()
                    }
                } else if (availableGroups.isEmpty()) {
                    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                        Text(
                            text = "No active group chats found.",
                            color = MaterialTheme.colorScheme.onSurfaceVariant
                        )
                    }
                } else {
                    LazyColumn {
                        items(availableGroups) { group ->
                            Card(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 4.dp)
                                    .clickable { selectedGroup = group },
                                colors = CardDefaults.cardColors(
                                    containerColor = MaterialTheme.colorScheme.surfaceVariant.copy(alpha = 0.4f)
                                )
                            ) {
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(12.dp),
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    CachedRallyLogoImage(
                                        rallyName = group.name ?: "",
                                        contentDescription = group.name,
                                        modifier = Modifier
                                            .size(50.dp)
                                            .clip(CircleShape),
                                        error = {
                                            Icon(
                                                imageVector = Icons.Default.DirectionsCar,
                                                contentDescription = null,
                                                modifier = Modifier.size(36.dp)
                                            )
                                        }
                                    )

                                    Spacer(modifier = Modifier.width(16.dp))

                                    Text(
                                        text = group.name ?: "Group Chat",
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 18.sp,
                                        modifier = Modifier.weight(1f)
                                    )

                                    val unread = unreadCounts[group.id] ?: 0
                                    if (unread > 0) {
                                        Badge {
                                            Text(if (unread > 99) "99+" else "$unread")
                                        }
                                        Spacer(modifier = Modifier.width(8.dp))
                                    }

                                    Icon(
                                        imageVector = Icons.Default.ChevronRight,
                                        contentDescription = null
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun MessageThreadView(
    groupName: String,
    person: PersonInfo,
    viewModel: ChatViewModel,
    blockedUserIds: Set<String> = emptySet(),
    onBlockUser: (String) -> Unit = {},
    onBack: () -> Unit
) {
    val messages by viewModel.messages.collectAsState()
    val groupMembers by viewModel.groupMembers.collectAsState()
    val profilesMap by viewModel.profilesMap.collectAsState()
    val readReceipts by viewModel.readReceipts.collectAsState()
    val canLoadMore by viewModel.canLoadMoreState.collectAsState()
    val isLoading by viewModel.isLoading.collectAsState()

    val visibleMessages = remember(messages, blockedUserIds) {
        messages.filter { it.senderId !in blockedUserIds }
    }

    var messageInput by remember { mutableStateOf("") }
    var sendError by remember { mutableStateOf<String?>(null) }
    var statusBanner by remember { mutableStateOf<String?>(null) }
    var selectedProfileForSheet by remember { mutableStateOf<PersonInfo?>(null) }
    var selectedMessageForReceipts by remember { mutableStateOf<Message?>(null) }
    var messageToReport by remember { mutableStateOf<Message?>(null) }
    var userToReport by remember { mutableStateOf<PersonInfo?>(null) }

    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()

    LaunchedEffect(Unit) {
        viewModel.loadMessages(isRefresh = true, currentUserId = person.id)
    }

    LaunchedEffect(visibleMessages.size) {
        if (visibleMessages.isNotEmpty()) {
            viewModel.markMessagesAsRead(person.id)
        }
    }

    LaunchedEffect(visibleMessages.firstOrNull()?.id, visibleMessages.size) {
        if (visibleMessages.isNotEmpty()) {
            listState.animateScrollToItem(0)
        }
    }

    DisposableEffect(viewModel.groupId) {
        ActiveChatTracker.setActiveGroup(viewModel.groupId)
        NotificationManager.resetGroupMessageCount(viewModel.groupId)
        onDispose {
            ActiveChatTracker.setActiveGroup(null)
        }
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Column(modifier = Modifier.fillMaxSize()) {
            Surface(
                tonalElevation = 4.dp,
                shadowElevation = 4.dp,
                modifier = Modifier.fillMaxWidth()
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    IconButton(onClick = onBack) {
                        Icon(
                            imageVector = Icons.AutoMirrored.Filled.ArrowBack,
                            contentDescription = "Back"
                        )
                    }

                    Spacer(modifier = Modifier.width(8.dp))

                    CachedRallyLogoImage(
                        rallyName = groupName,
                        contentDescription = groupName,
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape),
                        error = {
                            Icon(
                                imageVector = Icons.Default.DirectionsCar,
                                contentDescription = null,
                                modifier = Modifier.size(28.dp)
                            )
                        }
                    )

                    Spacer(modifier = Modifier.width(12.dp))

                    Text(
                        text = groupName,
                        fontWeight = FontWeight.Bold,
                        fontSize = 18.sp
                    )
                }
            }

            LazyColumn(
                state = listState,
                reverseLayout = true,
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .padding(horizontal = 12.dp)
            ) {
                items(visibleMessages, key = { it.id }) { message ->
                    val senderProfile = profilesMap[message.senderId]
                    val msgReceipts = readReceipts[message.id] ?: emptyList()
                    val totalMembers = groupMembers.size.coerceAtLeast(1)

                    MessageBubble(
                        message = message,
                        isCurrentUser = message.senderId == person.id,
                        senderProfile = senderProfile,
                        msgReceipts = msgReceipts,
                        totalMembers = totalMembers,
                        onAvatarClick = { profile ->
                            selectedProfileForSheet = profile
                        },
                        onReceiptClick = {
                            selectedMessageForReceipts = message
                        },
                        onReportMessage = {
                            messageToReport = message
                        },
                        onBlockUser = {
                            scope.launch {
                                blockUser(person.id, message.senderId).onSuccess {
                                    onBlockUser(message.senderId)
                                    statusBanner = "User blocked. Their messages are now hidden."
                                }
                            }
                        }
                    )
                }

                if (canLoadMore && visibleMessages.isNotEmpty()) {
                    item(key = "load_older") {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 12.dp),
                            contentAlignment = Alignment.Center
                        ) {
                            TextButton(
                                onClick = {
                                    scope.launch {
                                        viewModel.loadMessages(isRefresh = false, currentUserId = person.id)
                                    }
                                },
                                enabled = !isLoading
                            ) {
                                Text(if (isLoading) "Loading..." else "Load Older Messages")
                            }
                        }
                    }
                }
            }

            sendError?.let { err ->
                Text(
                    text = err,
                    color = MaterialTheme.colorScheme.error,
                    style = MaterialTheme.typography.bodySmall,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
                )
            }

            statusBanner?.let { info ->
                Text(
                    text = info,
                    color = MaterialTheme.colorScheme.primary,
                    style = MaterialTheme.typography.bodySmall,
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp)
                )
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                OutlinedTextField(
                    value = messageInput,
                    onValueChange = {
                        messageInput = it
                        sendError = null
                    },
                    placeholder = { Text("Message") },
                    modifier = Modifier.weight(1f),
                    singleLine = true,
                    shape = RoundedCornerShape(24.dp)
                )

                Spacer(modifier = Modifier.width(8.dp))

                IconButton(
                    onClick = {
                        val contentToSend = messageInput.trim()
                        if (contentToSend.isNotBlank()) {
                            scope.launch {
                                val err = viewModel.sendMessage(contentToSend, person.id)
                                if (err == null) {
                                    messageInput = ""
                                    sendError = null
                                } else {
                                    sendError = err
                                }
                            }
                        }
                    },
                    enabled = messageInput.isNotBlank()
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Filled.Send,
                        contentDescription = "Send",
                        tint = if (messageInput.isNotBlank()) MaterialTheme.colorScheme.primary else Color.Gray
                    )
                }
            }
        }

        // Selected Profile Dialog Sheet
        selectedProfileForSheet?.let { profile ->
            UserProfileSheetDialog(
                user = profile,
                isSelf = profile.id == person.id,
                isBlocked = profile.id in blockedUserIds,
                onReportUser = {
                    selectedProfileForSheet = null
                    userToReport = profile
                },
                onBlockUser = {
                    scope.launch {
                        blockUser(person.id, profile.id).onSuccess {
                            onBlockUser(profile.id)
                            selectedProfileForSheet = null
                            statusBanner = "${profile.name} has been blocked."
                        }
                    }
                },
                onDismiss = { selectedProfileForSheet = null }
            )
        }

        messageToReport?.let { targetMsg ->
            ReportContentDialog(
                title = "Report Message",
                subtitle = "Message: \"${targetMsg.content.take(80)}\"",
                onSubmit = { reason, details ->
                    scope.launch {
                        submitReport(
                            ReportInsertRow(
                                reporterId = person.id,
                                reportedUserId = targetMsg.senderId,
                                messageId = targetMsg.id,
                                groupId = viewModel.groupId,
                                messageExcerpt = targetMsg.content.take(200),
                                reason = reason.label,
                                details = details.ifBlank { null }
                            )
                        ).onSuccess {
                            statusBanner = "Report submitted. Thank you for helping keep the community safe."
                        }
                        messageToReport = null
                    }
                },
                onDismiss = { messageToReport = null }
            )
        }

        userToReport?.let { targetUser ->
            ReportContentDialog(
                title = "Report ${targetUser.name}",
                subtitle = "Report abusive behavior or objectionable profile content.",
                onSubmit = { reason, details ->
                    scope.launch {
                        submitReport(
                            ReportInsertRow(
                                reporterId = person.id,
                                reportedUserId = targetUser.id,
                                groupId = viewModel.groupId,
                                reason = reason.label,
                                details = details.ifBlank { null }
                            )
                        ).onSuccess {
                            statusBanner = "User report submitted for admin review."
                        }
                        userToReport = null
                    }
                },
                onDismiss = { userToReport = null }
            )
        }

        // Read Receipts Dialog Sheet
        selectedMessageForReceipts?.let { message ->
            val receipts = readReceipts[message.id] ?: emptyList()
            ReadReceiptsDialog(
                readReceipts = receipts,
                groupMembers = groupMembers,
                onDismiss = { selectedMessageForReceipts = null },
                onSelectUser = { user ->
                    selectedProfileForSheet = user
                }
            )
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
@Composable
fun MessageBubble(
    message: Message,
    isCurrentUser: Boolean,
    senderProfile: PersonInfo? = null,
    msgReceipts: List<ReadReceipt> = emptyList(),
    totalMembers: Int = 1,
    onAvatarClick: (PersonInfo) -> Unit = {},
    onReceiptClick: () -> Unit = {},
    onReportMessage: () -> Unit = {},
    onBlockUser: () -> Unit = {}
) {
    var menuExpanded by remember { mutableStateOf(false) }
    val firstName = remember(senderProfile?.name) {
        val raw = senderProfile?.name?.trim()
        if (raw.isNullOrBlank()) "User" else raw.split(" ").firstOrNull() ?: raw
    }

    val readCount = remember(msgReceipts) {
        msgReceipts.map { it.userId }.toSet().size
    }

    val formattedTime = remember(message.createdAt) {
        if (message.createdAt.contains("T")) {
            val parts = message.createdAt.split("T")
            if (parts.size >= 2) {
                val timePart = parts[1].take(5)
                "${parts[0].takeLast(5)} $timePart"
            } else message.createdAt.take(16).replace("T", " ")
        } else {
            message.createdAt.take(16)
        }
    }

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 4.dp),
        horizontalArrangement = if (isCurrentUser) Arrangement.End else Arrangement.Start,
        verticalAlignment = Alignment.Bottom
    ) {
        // Show avatar + first name ONLY for other users' messages
        if (!isCurrentUser) {
            Column(
                horizontalAlignment = Alignment.CenterHorizontally,
                modifier = Modifier
                    .padding(end = 6.dp)
                    .clickable {
                        onAvatarClick(senderProfile ?: PersonInfo(id = message.senderId, name = "User"))
                    }
            ) {
                CachedProfileImage(
                    userId = message.senderId,
                    contentDescription = firstName,
                    modifier = Modifier
                        .size(28.dp)
                        .clip(CircleShape),
                    error = {
                        Box(
                            modifier = Modifier
                                .size(28.dp)
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.primaryContainer),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.Default.Person,
                                contentDescription = null,
                                modifier = Modifier.size(18.dp),
                                tint = MaterialTheme.colorScheme.onPrimaryContainer
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = firstName,
                    fontSize = 9.sp,
                    fontWeight = FontWeight.Medium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
            }
        }

        // Message Content + Time & Read Receipt underneath
        Column(
            horizontalAlignment = if (isCurrentUser) Alignment.End else Alignment.Start,
            modifier = Modifier.padding(horizontal = 4.dp)
        ) {
            Box {
                Surface(
                    shape = RoundedCornerShape(
                        topStart = 16.dp,
                        topEnd = 16.dp,
                        bottomStart = if (isCurrentUser) 16.dp else 4.dp,
                        bottomEnd = if (isCurrentUser) 4.dp else 16.dp
                    ),
                    color = if (isCurrentUser) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.surfaceVariant,
                    modifier = if (!isCurrentUser) {
                        Modifier.combinedClickable(
                            onClick = {},
                            onLongClick = { menuExpanded = true }
                        )
                    } else Modifier
                ) {
                    Text(
                        text = message.content,
                        color = if (isCurrentUser) MaterialTheme.colorScheme.onPrimary else MaterialTheme.colorScheme.onSurfaceVariant,
                        modifier = Modifier.padding(horizontal = 14.dp, vertical = 10.dp)
                    )
                }

                if (!isCurrentUser) {
                    DropdownMenu(
                        expanded = menuExpanded,
                        onDismissRequest = { menuExpanded = false }
                    ) {
                        DropdownMenuItem(
                            text = { Text("Report Message") },
                            leadingIcon = { Icon(Icons.Default.Flag, contentDescription = null) },
                            onClick = {
                                menuExpanded = false
                                onReportMessage()
                            }
                        )
                        DropdownMenuItem(
                            text = { Text("Block User", color = MaterialTheme.colorScheme.error) },
                            leadingIcon = { Icon(Icons.Default.Block, contentDescription = null, tint = MaterialTheme.colorScheme.error) },
                            onClick = {
                                menuExpanded = false
                                onBlockUser()
                            }
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(4.dp))

            // Time + Read Receipt Indicator Underneath
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = if (isCurrentUser) Arrangement.End else Arrangement.Start,
                modifier = Modifier.padding(horizontal = 4.dp)
            ) {
                Text(
                    text = formattedTime,
                    fontSize = 10.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.7f)
                )

                Spacer(modifier = Modifier.width(6.dp))

                // Read Receipt Indicator: e.g. "3/5"
                Surface(
                    shape = RoundedCornerShape(8.dp),
                    color = MaterialTheme.colorScheme.primary.copy(alpha = 0.15f),
                    modifier = Modifier.clickable { onReceiptClick() }
                ) {
                    Text(
                        text = "$readCount/${maxOf(totalMembers, 1)}",
                        fontSize = 10.sp,
                        fontWeight = FontWeight.Bold,
                        color = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.padding(horizontal = 6.dp, vertical = 2.dp)
                    )
                }
            }
        }
    }
}

@Composable
fun ReadReceiptsDialog(
    readReceipts: List<ReadReceipt>,
    groupMembers: List<PersonInfo>,
    onDismiss: () -> Unit,
    onSelectUser: (PersonInfo) -> Unit
) {
    val readUserIds = remember(readReceipts) { readReceipts.map { it.userId }.toSet() }
    val readMap = remember(readReceipts) { readReceipts.associateBy { it.userId } }

    val readMembers = remember(groupMembers, readUserIds) {
        groupMembers.filter { it.id in readUserIds }
    }
    val unreadMembers = remember(groupMembers, readUserIds) {
        groupMembers.filter { it.id !in readUserIds }
    }

    Dialog(onDismissRequest = onDismiss) {
        Surface(
            shape = RoundedCornerShape(20.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(20.dp)
            ) {
                Text(
                    text = "Message Read Status",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    modifier = Modifier.padding(bottom = 4.dp)
                )
                Text(
                    text = "${readMembers.size} of ${groupMembers.size} members read this message",
                    fontSize = 13.sp,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.padding(bottom = 16.dp)
                )

                LazyColumn(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(300.dp)
                ) {
                    if (readMembers.isNotEmpty()) {
                        item {
                            Text(
                                text = "READ BY (${readMembers.size})",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.padding(vertical = 6.dp)
                            )
                        }
                        items(readMembers) { member ->
                            val receipt = readMap[member.id]
                            val timeStr = receipt?.readAt?.take(16)?.replace("T", " ") ?: "Read"
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 6.dp)
                                    .clickable {
                                        onDismiss()
                                        onSelectUser(member)
                                    }
                            ) {
                                CachedProfileImage(
                                    userId = member.id,
                                    contentDescription = member.name,
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(CircleShape)
                                )
                                Spacer(modifier = Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(text = member.name, fontWeight = FontWeight.Medium, fontSize = 15.sp)
                                    Text(text = timeStr, fontSize = 11.sp, color = MaterialTheme.colorScheme.onSurfaceVariant)
                                }
                                Icon(
                                    imageVector = Icons.Default.Check,
                                    contentDescription = "Read",
                                    tint = MaterialTheme.colorScheme.primary,
                                    modifier = Modifier.size(18.dp)
                                )
                            }
                        }
                    }

                    if (unreadMembers.isNotEmpty()) {
                        item {
                            Text(
                                text = "UNREAD (${unreadMembers.size})",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                color = MaterialTheme.colorScheme.outline,
                                modifier = Modifier.padding(top = 12.dp, bottom = 6.dp)
                            )
                        }
                        items(unreadMembers) { member ->
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(vertical = 6.dp)
                                    .clickable {
                                        onDismiss()
                                        onSelectUser(member)
                                    }
                            ) {
                                CachedProfileImage(
                                    userId = member.id,
                                    contentDescription = member.name,
                                    modifier = Modifier
                                        .size(36.dp)
                                        .clip(CircleShape)
                                )
                                Spacer(modifier = Modifier.width(12.dp))
                                Text(
                                    text = member.name,
                                    fontWeight = FontWeight.Medium,
                                    fontSize = 15.sp,
                                    modifier = Modifier.weight(1f)
                                )
                                Text(
                                    text = "Unread",
                                    fontSize = 11.sp,
                                    color = MaterialTheme.colorScheme.outline
                                )
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))

                Button(
                    onClick = onDismiss,
                    modifier = Modifier.align(Alignment.End)
                ) {
                    Text("Close")
                }
            }
        }
    }
}

@Composable
fun UserProfileSheetDialog(
    user: PersonInfo,
    isSelf: Boolean = false,
    isBlocked: Boolean = false,
    onReportUser: () -> Unit = {},
    onBlockUser: () -> Unit = {},
    onDismiss: () -> Unit
) {
    Dialog(onDismissRequest = onDismiss) {
        Surface(
            shape = RoundedCornerShape(20.dp),
            modifier = Modifier
                .fillMaxWidth()
                .padding(16.dp)
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(20.dp),
                horizontalAlignment = Alignment.CenterHorizontally
            ) {
                CachedProfileImage(
                    userId = user.id,
                    contentDescription = user.name,
                    modifier = Modifier
                        .size(90.dp)
                        .clip(CircleShape),
                    error = {
                        Box(
                            modifier = Modifier
                                .size(90.dp)
                                .clip(CircleShape)
                                .background(MaterialTheme.colorScheme.primaryContainer),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.Default.Person,
                                contentDescription = null,
                                modifier = Modifier.size(50.dp),
                                tint = MaterialTheme.colorScheme.onPrimaryContainer
                            )
                        }
                    }
                )

                Spacer(modifier = Modifier.height(12.dp))

                Text(text = user.name, fontSize = 22.sp, fontWeight = FontWeight.Bold)

                if (user.instaHandle.isNotBlank()) {
                    Text(
                        text = "@${user.instaHandle}",
                        color = MaterialTheme.colorScheme.primary,
                        fontWeight = FontWeight.Medium,
                        fontSize = 14.sp
                    )
                }

                if (user.carModel.isNotBlank()) {
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = user.carModel,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Normal
                    )
                }

                if (user.bio.isNotBlank()) {
                    Spacer(modifier = Modifier.height(8.dp))
                    Text(
                        text = user.bio,
                        fontSize = 13.sp,
                        color = MaterialTheme.colorScheme.onSurfaceVariant
                    )
                }

                if (!isSelf) {
                    Spacer(modifier = Modifier.height(16.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp)
                    ) {
                        OutlinedButton(
                            onClick = onReportUser,
                            modifier = Modifier.weight(1f)
                        ) {
                            Icon(Icons.Default.Flag, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(modifier = Modifier.width(4.dp))
                            Text("Report", fontSize = 12.sp)
                        }
                        if (!isBlocked) {
                            OutlinedButton(
                                onClick = onBlockUser,
                                colors = ButtonDefaults.outlinedButtonColors(contentColor = MaterialTheme.colorScheme.error),
                                modifier = Modifier.weight(1f)
                            ) {
                                Icon(Icons.Default.Block, contentDescription = null, modifier = Modifier.size(16.dp))
                                Spacer(modifier = Modifier.width(4.dp))
                                Text("Block", fontSize = 12.sp)
                            }
                        }
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))

                Button(onClick = onDismiss) {
                    Text("Close")
                }
            }
        }
    }
}

@Composable
fun ReportContentDialog(
    title: String,
    subtitle: String,
    onSubmit: (ReportReason, String) -> Unit,
    onDismiss: () -> Unit
) {
    var selectedReason by remember { mutableStateOf(ReportReason.HARASSMENT) }
    var details by remember { mutableStateOf("") }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(title) },
        text = {
            Column {
                Text(subtitle, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
                Spacer(modifier = Modifier.height(12.dp))
                ReportReason.entries.forEach { reason ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { selectedReason = reason }
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        RadioButton(
                            selected = selectedReason == reason,
                            onClick = { selectedReason = reason }
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(reason.label, style = MaterialTheme.typography.bodyMedium)
                    }
                }
                Spacer(modifier = Modifier.height(8.dp))
                OutlinedTextField(
                    value = details,
                    onValueChange = { details = it },
                    label = { Text("Additional details (optional)") },
                    modifier = Modifier.fillMaxWidth()
                )
            }
        },
        confirmButton = {
            Button(
                onClick = { onSubmit(selectedReason, details.trim()) },
                colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error)
            ) {
                Text("Submit Report")
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) {
                Text("Cancel")
            }
        }
    )
}
