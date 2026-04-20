import 'package:flutter/material.dart';
import 'dart:async';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../screens/chat_screen.dart';

class ChatNotificationWidget extends StatefulWidget {
  const ChatNotificationWidget({super.key});

  @override
  State<ChatNotificationWidget> createState() => _ChatNotificationWidgetState();
}

class _ChatNotificationWidgetState extends State<ChatNotificationWidget> {
  int _unreadCount = 0;
  List<Map<String, dynamic>> _unreadMessages = [];
  bool _isLoading = false;
  String? _token;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _getToken();
    _loadUnreadCount();
    
    // Set up periodic refresh every 8 seconds for near-realtime feel
    _refreshTimer = Timer.periodic(const Duration(seconds: 8), (timer) {
      if (_token != null) {
        _loadUnreadCount();
        _loadUnreadMessages();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _getToken() async {
    final token = await AuthStorage.getToken();
    setState(() {
      _token = token;
    });
    if (token != null) {
      _loadUnreadCount();
      _loadUnreadMessages();
    }
  }

  Future<void> _loadUnreadCount() async {
    if (_token == null) return;
    
    try {
      final count = await ApiService.getUnreadMessageCount(_token!);
      setState(() {
        _unreadCount = count;
      });
    } catch (e) {
      print("Error loading unread count: $e");
    }
  }

  Future<void> _loadUnreadMessages() async {
    if (_token == null) return;
    
    setState(() {
      _isLoading = true;
    });

    try {
      final messages = await ApiService.getUnreadMessages(_token!);
      setState(() {
        _unreadMessages = messages ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print("Error loading unread messages: $e");
    }
  }

  void _refreshNotifications() {
    final before = _unreadMessages.length;
    _loadUnreadCount();
    _loadUnreadMessages().then((_) {
      final after = _unreadMessages.length;
      if (after > before && mounted) {
        final newCount = after - before;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newCount == 1
                ? 'You have a new message'
                : 'You have $newCount new messages'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      onSelected: (value) {
        if (value == 'chat') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ChatScreen()),
          ).then((_) => _refreshNotifications());
        }
      },
      itemBuilder: (BuildContext context) => [
        if (_unreadMessages.isNotEmpty) ...[
          const PopupMenuItem<String>(
            value: 'header',
            enabled: false,
            child: Text(
              'Unread Messages',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          ..._unreadMessages.take(5).map((message) => PopupMenuItem<String>(
            value: 'noop',
            onTap: () {
              // Navigate into ChatScreen with the sender preselected
              Future.microtask(() {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ChatScreen(initialUsername: message['sender_username']),
                  ),
                ).then((_) => _refreshNotifications());
              });
            },
            child: Container(
              constraints: const BoxConstraints(maxWidth: 250),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        child: Text(
                          message['sender_username'][0].toUpperCase(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'From: ${message['sender_username']} (ID: ${message['sender_id'] ?? 'N/A'})',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message['content'],
                    style: const TextStyle(fontSize: 11),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _formatTimestamp(message['timestamp']),
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          )),
          if (_unreadMessages.length > 5)
            PopupMenuItem<String>(
              value: 'more',
              enabled: false,
              child: Text(
                '... and ${_unreadMessages.length - 5} more',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          const PopupMenuDivider(),
        ],
        const PopupMenuItem<String>(
          value: 'chat',
          child: Row(
            children: [
              Icon(Icons.chat, color: Colors.blue),
              SizedBox(width: 8),
              Text('Open Chat'),
            ],
          ),
        ),
        if (_unreadMessages.isNotEmpty)
          const PopupMenuItem<String>(
            value: 'mark_all_read',
            enabled: false,
            child: Text(
              'Messages will be marked as read when you open the chat',
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
      ],
      child: Stack(
        children: [
          IconButton(
            icon: const Icon(Icons.chat),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const ChatScreen()),
            ).then((_) => _refreshNotifications()),
          ),
          if (_unreadCount > 0)
            Positioned(
              right: 10,
              top: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _unreadCount > 99 ? '99+' : '$_unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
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
}
