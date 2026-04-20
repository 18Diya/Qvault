import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/theme_toggle_button.dart';
import '../widgets/copyable_text.dart';

class ChatScreen extends StatefulWidget {
  final String? initialUsername;
  final VoidCallback? onToggleTheme;
  final bool isDarkMode;
  const ChatScreen({super.key, this.initialUsername, this.onToggleTheme, this.isDarkMode = false});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _chatRooms = [];
  String? _selectedUser;
  bool _isLoading = false;
  bool _isSearching = false;
  bool _roomsLoading = false;
  String? _token;
  String? _currentUsername;

  @override
  void initState() {
    super.initState();
    _getToken();
    // Refresh notifications when chat screen is opened
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshNotifications();
    });
  }

  Future<void> _getToken() async {
    final token = await AuthStorage.getToken();
    final username = AuthStorage.getUsername();
    setState(() {
      _token = token;
      _currentUsername = username;
    });
    if (token != null) {
      await _loadChatRooms();
      if (widget.initialUsername != null) {
        await _selectUser(widget.initialUsername!);
      }
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.length < 2 || _token == null) return;
    
    setState(() {
      _isSearching = true;
    });

    try {
      final results = await ApiService.searchUsers(query, _token!);
      setState(() {
        _searchResults = results ?? [];
        _isSearching = false;
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error searching users: $e')),
      );
    }
  }

  Future<void> _selectUser(String username) async {
    setState(() {
      _selectedUser = username;
      _messages = [];
    });
    
    await _loadChatHistory();
    _searchController.clear();
    _searchResults.clear();
  }

  Future<void> _loadChatHistory() async {
    if (_selectedUser == null || _token == null) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final messages = await ApiService.getChatHistory(_selectedUser!, _token!);
      setState(() {
        _messages = messages ?? [];
        _isLoading = false;
      });
      
      // Scroll to bottom
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading chat history: $e')),
      );
    }
  }

  Future<void> _loadChatRooms() async {
    if (_token == null) return;
    setState(() {
      _roomsLoading = true;
    });
    try {
      final rooms = await ApiService.getChatRooms(_token!);
      setState(() {
        _chatRooms = rooms ?? [];
        _roomsLoading = false;
      });
    } catch (e) {
      setState(() {
        _roomsLoading = false;
      });
    }
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty || 
        _selectedUser == null || 
        _token == null) return;

    final content = _messageController.text.trim();
    _messageController.clear();

    // Add message to local list immediately
    final newMessage = {
      'id': DateTime.now().millisecondsSinceEpoch,
      'sender_username': await AuthStorage.getUsername() ?? 'Unknown',
      'recipient_username': _selectedUser,
      'content': content,
      'timestamp': DateTime.now().toIso8601String(),
      'is_read': false,
    };

    setState(() {
      _messages.add(newMessage);
    });

    // Scroll to bottom
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });

    // Send message to server
    try {
      await ApiService.sendMessage(_selectedUser!, content, _token!);
      // Refresh notifications after sending message
      _refreshNotifications();
      // Refresh chat rooms list so the conversation appears/updates
      _loadChatRooms();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error sending message: $e')),
      );
    }
  }

  void _refreshNotifications() {
    // This will be called from the parent widget to refresh notifications
    // You can add any additional refresh logic here if needed
    // For now, we'll just reload the chat history if a user is selected
    _loadChatRooms();
    if (_selectedUser != null) {
      _loadChatHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_selectedUser != null ? 'Chat with $_selectedUser' : 'Chat'),
        centerTitle: true,
        actions: [
          if (widget.onToggleTheme != null)
            ThemeToggleIconButton(
              isDarkMode: widget.isDarkMode,
              onToggle: widget.onToggleTheme!,
            ),
          if (_selectedUser != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadChatHistory,
            ),
        ],
      ),
      body: Center(
        child: FractionallySizedBox(
          widthFactor: 0.5, // Cover only half of the page width
          child: Row(
            children: [
              // Left: Chat Rooms List (like WhatsApp)
              Container(
                width: 260,
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  border: Border(right: BorderSide(color: Colors.grey[300]!)),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      alignment: Alignment.centerLeft,
                      child: const Text(
                        'Chats',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      child: _roomsLoading
                          ? const Center(child: CircularProgressIndicator())
                          : _chatRooms.isEmpty
                              ? const Center(child: Text('No conversations yet'))
                              : ListView.builder(
                                  itemCount: _chatRooms.length,
                                  itemBuilder: (context, index) {
                                    final room = _chatRooms[index];
                                    final otherUsername = _resolveOtherUser(room);
                                    final isSelected = otherUsername == _selectedUser;
                                    return ListTile(
                                      selected: isSelected,
                                      leading: CircleAvatar(
                                        backgroundColor: Theme.of(context).colorScheme.primary,
                                        child: Text(
                                          otherUsername.substring(0, 1).toUpperCase(),
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      title: Text(otherUsername),
                                      subtitle: Text(
                                        room['last_message'] ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      trailing: (room['unread_count'] ?? 0) > 0
                                          ? Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.red,
                                                borderRadius: BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '${room['unread_count']}',
                                                style: const TextStyle(color: Colors.white, fontSize: 12),
                                              ),
                                            )
                                          : null,
                                      onTap: () async {
                                        await _selectUser(otherUsername);
                                      },
                                    );
                                  },
                                ),
                    ),
                  ],
                ),
              ),
              // Right: Chat area
              Expanded(
                child: Column(
                  children: [
                    // Search Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        border: Border(bottom: BorderSide(color: Colors.grey[300]!)),
                      ),
                      child: Column(
                        children: [
                          TextField(
                            controller: _searchController,
                            decoration: InputDecoration(
                              hintText: 'Search users by username...',
                              prefixIcon: const Icon(Icons.search),
                              suffixIcon: _isSearching
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : null,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            onChanged: (value) {
                              if (value.length >= 2) {
                                _searchUsers(value);
                              } else {
                                setState(() {
                                  _searchResults.clear();
                                });
                              }
                            },
                          ),
                          if (_searchResults.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: _searchResults.length,
                                itemBuilder: (context, index) {
                                  final user = _searchResults[index];
                                  return ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: Theme.of(context).colorScheme.primary,
                                      child: Text(
                                        user['username'][0].toUpperCase(),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    title: Text(user['username']),
                                    onTap: () => _selectUser(user['username']),
                                  );
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    
                    // Chat Section
                    if (_selectedUser != null) ...[
                      Expanded(
                        child: _isLoading
                            ? const Center(child: CircularProgressIndicator())
                            : _messages.isEmpty
                                ? const Center(
                                    child: Text(
                                      'No messages yet. Start the conversation!',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollController,
                                    padding: const EdgeInsets.all(16),
                                    itemCount: _messages.length,
                                    itemBuilder: (context, index) {
                                      final message = _messages[index];
                                      final isMe = message['sender_username'] == (_currentUsername ?? 'Unknown');
                                      return _buildMessageBubble(message, isMe);
                                    },
                                  ),
                      ),
                      
                      // Message Input
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border(top: BorderSide(color: Colors.grey[300]!)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _messageController,
                                decoration: InputDecoration(
                                  hintText: 'Type a message...',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                ),
                                onSubmitted: (_) => _sendMessage(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FloatingActionButton(
                              onPressed: _sendMessage,
                              mini: true,
                              child: const Icon(Icons.send),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // Welcome message when no user is selected
                      Expanded(
                        child: Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Search or select a chat to start messaging',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Use the search bar above or choose from the left',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> message, bool isMe) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: () {
          // Copy message content to clipboard
          _copyMessageToClipboard(message['content']);
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: isMe 
                ? Theme.of(context).colorScheme.primary
                : Colors.grey[200],
            borderRadius: BorderRadius.circular(16).copyWith(
              bottomRight: isMe ? const Radius.circular(4) : null,
              bottomLeft: !isMe ? const Radius.circular(4) : null,
            ),
            border: Border.all(
              color: Colors.grey.withOpacity(0.3),
              width: 1,
            ),
          ),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.7,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMe) ...[
                // Show sender username for messages from others
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'From: ${message['sender_username']}',
                        style: TextStyle(
                          color: Colors.grey[700],
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.copy,
                      size: 12,
                      color: Colors.grey[600],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      message['content'],
                      style: TextStyle(
                        color: isMe ? Colors.white : Colors.black87,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.copy,
                      size: 12,
                      color: Colors.white70,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _formatTimestamp(message['timestamp']),
                style: TextStyle(
                  color: isMe ? Colors.white70 : Colors.grey[600],
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _copyMessageToClipboard(String content) {
    Clipboard.setData(ClipboardData(text: content));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Message copied to clipboard!'),
        duration: Duration(seconds: 2),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatTimestamp(String timestamp) {
    try {
      final dateTime = DateTime.parse(timestamp);
      final now = DateTime.now();
      final difference = now.difference(dateTime);
      
      if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Unknown time';
    }
  }

  String _resolveOtherUser(Map<String, dynamic> room) {
    final String me = _currentUsername ?? '';
    final String user1 = (room['user1_username'] ?? '').toString();
    final String user2 = (room['user2_username'] ?? '').toString();
    if (user1 == me) return user2;
    if (user2 == me) return user1;
    return user1.isNotEmpty ? user1 : user2;
  }

  @override
  void dispose() {
    _searchController.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}
