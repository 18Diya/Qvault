import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';

class SecretSharingManagerScreen extends StatefulWidget {
  const SecretSharingManagerScreen({super.key});

  @override
  State<SecretSharingManagerScreen> createState() => _SecretSharingManagerScreenState();
}

class _SecretSharingManagerScreenState extends State<SecretSharingManagerScreen> {
  List<Map<String, dynamic>> _entries = [];
  bool _isLoading = false;
  String _selectedTab = 'active'; // active, expired, used

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    setState(() => _isLoading = true);
    
    // Note: This would require a new API endpoint to list secret sharing entries
    // For now, we'll show a placeholder
    
    setState(() {
      _entries = [
        {
          'entry_id': '550e8400-e29b-41d4-a716-446655440000',
          'created_at': '2024-12-27T10:30:00Z',
          'expires_at': '2024-12-28T10:30:00Z',
          'threshold': 2,
          'total_shares': 3,
          'used': false,
          'is_expired': false,
          'preview': 'Confidential business plan...',
        },
        {
          'entry_id': '550e8400-e29b-41d4-a716-446655440001',
          'created_at': '2024-12-26T15:20:00Z',
          'expires_at': null,
          'threshold': 3,
          'total_shares': 5,
          'used': true,
          'is_expired': false,
          'preview': 'API keys and credentials...',
        },
      ];
      _isLoading = false;
    });
  }

  List<Map<String, dynamic>> get _filteredEntries {
    switch (_selectedTab) {
      case 'expired':
        return _entries.where((e) => e['is_expired'] == true).toList();
      case 'used':
        return _entries.where((e) => e['used'] == true).toList();
      default:
        return _entries.where((e) => e['used'] == false && e['is_expired'] == false).toList();
    }
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard!')),
    );
  }

  Future<void> _showEntryDetails(Map<String, dynamic> entry) async {
    final token = AuthStorage.getToken();
    if (token == null) return;

    // Load detailed entry status
    final status = await ApiService.getSecretSharingEntryStatus(
      entryId: entry['entry_id'],
      token: token,
    );

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('📊 Entry Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Entry ID', entry['entry_id']),
              _buildDetailRow('Created', _formatDate(entry['created_at'])),
              if (entry['expires_at'] != null)
                _buildDetailRow('Expires', _formatDate(entry['expires_at'])),
              _buildDetailRow('Threshold', '${entry['threshold']} of ${entry['total_shares']}'),
              _buildDetailRow('Status', _getStatusText(entry)),
              if (status != null && status['metadata'] != null) ...[
                const SizedBox(height: 12),
                const Text(
                  'Technical Details:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                _buildDetailRow('Algorithm', status['metadata']['algorithm'] ?? 'Unknown'),
                _buildDetailRow('Scheme', status['metadata']['sharing_scheme'] ?? 'Unknown'),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          if (!entry['used'] && !entry['is_expired'])
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(
                  context,
                  '/secret-sharing-decrypt',
                  arguments: entry['entry_id'],
                );
              },
              child: const Text('Decrypt'),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(value),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return 'Never';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateStr;
    }
  }

  String _getStatusText(Map<String, dynamic> entry) {
    if (entry['used'] == true) return '✅ Used';
    if (entry['is_expired'] == true) return '⏰ Expired';
    return '🟢 Active';
  }

  Color _getStatusColor(Map<String, dynamic> entry) {
    if (entry['used'] == true) return Colors.grey;
    if (entry['is_expired'] == true) return Colors.red;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🗂️ Secret Sharing Manager'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Tab Bar
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(25),
            ),
            child: Row(
              children: [
                _buildTabButton('active', 'Active', Icons.check_circle),
                _buildTabButton('used', 'Used', Icons.done_all),
                _buildTabButton('expired', 'Expired', Icons.schedule),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredEntries.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _filteredEntries.length,
                        itemBuilder: (context, index) {
                          final entry = _filteredEntries[index];
                          return _buildEntryCard(entry);
                        },
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, '/secret-sharing-encrypt'),
        icon: const Icon(Icons.add),
        label: const Text('New Entry'),
      ),
    );
  }

  Widget _buildTabButton(String value, String label, IconData icon) {
    final isSelected = _selectedTab == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedTab = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(25),
            boxShadow: isSelected
                ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.blue : Colors.grey.shade600,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  color: isSelected ? Colors.blue : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    String message;
    IconData icon;
    
    switch (_selectedTab) {
      case 'expired':
        message = 'No expired entries';
        icon = Icons.schedule;
        break;
      case 'used':
        message = 'No used entries';
        icon = Icons.done_all;
        break;
      default:
        message = 'No active entries\nCreate your first secret sharing entry!';
        icon = Icons.security;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
          if (_selectedTab == 'active') ...[
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/secret-sharing-encrypt'),
              icon: const Icon(Icons.add),
              label: const Text('Create Entry'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildEntryCard(Map<String, dynamic> entry) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => _showEntryDetails(entry),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(entry).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _getStatusText(entry),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: _getStatusColor(entry),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${entry['threshold']}-of-${entry['total_shares']}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Preview Text
              Text(
                entry['preview'] ?? 'No preview available',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),

              // Entry ID
              Row(
                children: [
                  Icon(Icons.key, size: 16, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      entry['entry_id'],
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 16),
                    onPressed: () => _copyToClipboard(entry['entry_id'], 'Entry ID'),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),

              // Footer Row
              Row(
                children: [
                  Icon(Icons.schedule, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 4),
                  Text(
                    'Created ${_formatDate(entry['created_at'])}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const Spacer(),
                  if (entry['expires_at'] != null) ...[
                    Icon(Icons.timer, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(
                      'Expires ${_formatDate(entry['expires_at'])}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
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