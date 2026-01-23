import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/team_model.dart';
import '../services/supabase_service.dart';
import '../services/auth_service.dart';

class TeamChatScreen extends StatefulWidget {
  final TeamModel team;

  const TeamChatScreen({super.key, required this.team});

  @override
  State<TeamChatScreen> createState() => _TeamChatScreenState();
}

class _TeamChatScreenState extends State<TeamChatScreen> {
  final SupabaseService _supabaseService = SupabaseService();
  final AuthService _authService = AuthService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadMessages();
    // Delay subscription slightly to ensure messages are loaded first
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        _subscribeToMessages();
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages() async {
    setState(() => _isLoading = true);
    final messages = await _supabaseService.getTeamMessages(widget.team.id);
    if (mounted) {
      setState(() {
        _messages = messages;
        _isLoading = false;
      });
      _scrollToBottom();
    }
  }

  void _subscribeToMessages() {
    _supabaseService.subscribeToTeamMessages(widget.team.id, (payload) {
      if (!mounted) return;

      print('📨 Real-time payload: $payload');

      final event = payload['event'];
      final messageId = payload['id'];

      setState(() {
        if (event == 'insert') {
          // Add new message if not already present
          final exists = _messages.any((msg) => msg['id'] == messageId);
          if (!exists) {
            _messages.add(payload);
            _messages.sort((a, b) =>
                DateTime.parse(a['created_at']).compareTo(DateTime.parse(b['created_at']))
            );
            _scrollToBottom();
          }
        } else if (event == 'update') {
          // Update existing message
          final index = _messages.indexWhere((msg) => msg['id'] == messageId);
          if (index != -1) {
            // Keep the position but update the content
            _messages[index] = {..._messages[index], ...payload};
          } else {
            // Message not found, reload all
            _loadMessages();
          }
        } else if (event == 'delete') {
          // Remove deleted message
          _messages.removeWhere((msg) => msg['id'] == messageId);
        }
      });
    });
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _sendMessage({String? photoUrl, String? messageType}) async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty && photoUrl == null) return;

    final userId = _authService.currentUser?.id;
    if (userId == null) return;

    final textToSend = messageText;
    _messageController.clear();
    setState(() => _isSending = true);

    final success = await _supabaseService.sendMessage(
      widget.team.id,
      userId,
      textToSend.isEmpty ? '📷 Photo' : textToSend,
      photoUrl: photoUrl,
      messageType: messageType ?? 'text',
    );

    if (mounted) {
      setState(() => _isSending = false);

      if (!success) {
        _messageController.text = textToSend;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to send'), backgroundColor: Colors.red),
        );
      } else {
        // Reload to ensure we have the latest
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) _loadMessages();
        });
      }
    }
  }

  Future<void> _pickAndSendImage() async {
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );

    if (image == null) return;

    setState(() => _isSending = true);

    final photoUrl = await _supabaseService.uploadChatPhoto(
      widget.team.id,
      File(image.path),
    );

    if (photoUrl != null) {
      await _sendMessage(photoUrl: photoUrl, messageType: 'photo');
    } else {
      setState(() => _isSending = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Upload failed'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _deleteMessage(String messageId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete message?'),
        content: const Text('This message will be deleted for everyone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      // Optimistically remove from UI
      setState(() => _messages.removeWhere((msg) => msg['id'] == messageId));

      final deletedId = await _supabaseService.deleteMessage(messageId);

      if (deletedId == null && mounted) {
        // Restore if failed
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to delete'), backgroundColor: Colors.red),
        );
        _loadMessages();
      }
    }
  }

  Future<void> _editMessage(String messageId, String currentMessage) async {
    final controller = TextEditingController(text: currentMessage);

    final newMessage = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Edit message'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('SAVE'),
          ),
        ],
      ),
    );

    if (newMessage != null && newMessage.isNotEmpty && newMessage != currentMessage) {
      // Optimistically update UI
      final index = _messages.indexWhere((msg) => msg['id'] == messageId);
      if (index != -1) {
        final oldMessage = _messages[index]['message'];
        setState(() {
          _messages[index]['message'] = newMessage;
          _messages[index]['updated_at'] = DateTime.now().toUtc().toIso8601String();
        });

        // Update on server
        final updated = await _supabaseService.updateMessage(messageId, newMessage);

        if (updated == null && mounted) {
          // Restore if failed
          setState(() {
            if (index < _messages.length) {
              _messages[index]['message'] = oldMessage;
            }
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to edit'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundImage: widget.team.teamLogo != null
                  ? NetworkImage(widget.team.teamLogo!)
                  : null,
              child: widget.team.teamLogo == null
                  ? const Icon(Icons.groups, size: 20, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.team.teamName,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const Text(
                    'Team Chat',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No messages yet', style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                  const SizedBox(height: 8),
                  Text('Start the conversation!', style: TextStyle(color: Colors.grey[500], fontSize: 14)),
                ],
              ),
            )
                : ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(12),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                final isMe = message['user_id'] == _authService.currentUser?.id;

                bool showDateSeparator = false;
                if (index == 0) {
                  showDateSeparator = true;
                } else {
                  final prevDate = DateTime.parse(_messages[index - 1]['created_at']).toLocal();
                  final currentDate = DateTime.parse(message['created_at']).toLocal();
                  showDateSeparator = prevDate.day != currentDate.day ||
                      prevDate.month != currentDate.month ||
                      prevDate.year != currentDate.year;
                }

                return Column(
                  children: [
                    if (showDateSeparator) _buildDateSeparator(message['created_at']),
                    _buildMessageBubble(message, isMe),
                  ],
                );
              },
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    onPressed: _isSending ? null : _pickAndSendImage,
                    icon: Icon(
                      Icons.image,
                      color: _isSending ? Colors.grey : const Color(0xFF6366F1),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F5),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _messageController,
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        ),
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        enabled: !_isSending,
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      onPressed: _isSending ? null : _sendMessage,
                      icon: _isSending
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                          : const Icon(Icons.send, color: Colors.white, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSeparator(String dateStr) {
    final date = DateTime.parse(dateStr).toLocal();
    final now = DateTime.now();

    String text;
    if (date.day == now.day && date.month == now.month && date.year == now.year) {
      text = 'Today';
    } else if (date.day == now.day - 1 && date.month == now.month && date.year == now.year) {
      text = 'Yesterday';
    } else {
      text = '${date.day}/${date.month}/${date.year}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: Colors.grey[300])),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(child: Divider(color: Colors.grey[300])),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message, bool isMe) {
    final userName = message['users']?['name'] as String? ?? 'Unknown';
    final messageText = message['message'] as String;
    final messageType = message['message_type'] ?? 'text';
    final photoUrl = message['photo_url'];
    final timestamp = DateTime.parse(message['created_at']).toLocal();
    final isEdited = message['updated_at'] != null &&
        message['updated_at'] != message['created_at'];

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: isMe
            ? () {
          showModalBottomSheet(
            context: context,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (messageType == 'text')
                    ListTile(
                      leading: const Icon(Icons.edit, color: Color(0xFF6366F1)),
                      title: const Text('Edit'),
                      onTap: () {
                        Navigator.pop(context);
                        _editMessage(message['id'], messageText);
                      },
                    ),
                  if (messageType == 'text')
                    ListTile(
                      leading: const Icon(Icons.copy, color: Colors.grey),
                      title: const Text('Copy'),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: messageText));
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Message copied')),
                        );
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.delete, color: Colors.red),
                    title: const Text('Delete'),
                    onTap: () {
                      Navigator.pop(context);
                      _deleteMessage(message['id']);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          );
        }
            : null,
        child: Container(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            gradient: isMe
                ? const LinearGradient(
              colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
            )
                : null,
            color: isMe ? null : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 16 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 16),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 5,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    userName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF6366F1),
                    ),
                  ),
                ),
              if (messageType == 'photo' && photoUrl != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    photoUrl,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return const SizedBox(
                        height: 200,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    },
                    errorBuilder: (context, error, stackTrace) {
                      return const Padding(
                        padding: EdgeInsets.all(8.0),
                        child: Text('Failed to load image'),
                      );
                    },
                  ),
                ),
              if (messageText != '📷 Photo')
                Text(
                  messageText,
                  style: TextStyle(
                    fontSize: 15,
                    color: isMe ? Colors.white : Colors.black87,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${timestamp.hour % 12 == 0 ? 12 : timestamp.hour % 12}:${timestamp.minute.toString().padLeft(2, '0')} ${timestamp.hour >= 12 ? 'PM' : 'AM'}',
                    style: TextStyle(
                      fontSize: 11,
                      color: isMe ? Colors.white.withOpacity(0.8) : Colors.grey[600],
                    ),
                  ),
                  if (isEdited) ...[
                    const SizedBox(width: 4),
                    Text(
                      '(edited)',
                      style: TextStyle(
                        fontSize: 10,
                        fontStyle: FontStyle.italic,
                        color: isMe ? Colors.white.withOpacity(0.7) : Colors.grey[500],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
