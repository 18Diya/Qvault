import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_storage.dart';
import '../widgets/theme_toggle_button.dart';

class SendReceiveScreen extends StatefulWidget {
	final VoidCallback? onToggleTheme;
	final bool isDarkMode;
	const SendReceiveScreen({super.key, this.onToggleTheme, this.isDarkMode = false});
	@override
	State<SendReceiveScreen> createState() => _SendReceiveScreenState();
}

class _SendReceiveScreenState extends State<SendReceiveScreen> with SingleTickerProviderStateMixin {
	late TabController _tabController;
	List<dynamic> _generated = [];
	List<dynamic> _received = [];
	bool _loading = true;
	final Map<int, TextEditingController> _recipientControllers = {};
	final Set<int> _markedRead = {};
	final Map<int, List<Map<String, dynamic>>> _suggestionsPerItem = {};
	final Map<int, bool> _searchingPerItem = {};

	@override
	void initState() {
		super.initState();
		_tabController = TabController(length: 2, vsync: this);
		_fetchAll();
	}

	@override
	void dispose() {
		_tabController.dispose();
		for (final c in _recipientControllers.values) {
			c.dispose();
		}
		super.dispose();
	}

	Future<void> _fetchAll() async {
		final token = AuthStorage.getToken();
		if (token == null) {
			setState(() => _loading = false);
			return;
		}
		setState(() => _loading = true);
		final gen = await ApiService.listGeneratedQR(token);
		final rec = await ApiService.listReceivedShares(token);
		if (!mounted) return;
		setState(() {
			_generated = gen;
			_received = rec;
			_loading = false;
		});
	}

	Future<void> _sendItem(int itemId) async {
		final token = AuthStorage.getToken();
		if (token == null) return;
		final controller = _recipientControllers[itemId] ?? TextEditingController();
		final username = controller.text.trim();
		if (username.isEmpty) return;
		// Optionally include decryption key if present on generated item
		final item = _generated.firstWhere((e) => e['id'] == itemId) as Map<String, dynamic>;
		final ok = await ApiService.sendShare(
			token: token,
			qrItemId: itemId,
			recipientUsername: username,
			decryptionKey: item['decryption_key'] as String?,
		);
		if (!mounted) return;
		if (ok) {
			ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sent')));
			controller.clear();
			setState(() => _suggestionsPerItem[itemId] = []);
		} else {
			ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to send')));
		}
	}

	Future<void> _markReadIfNeeded(int shareId) async {
		if (_markedRead.contains(shareId)) return;
		final token = AuthStorage.getToken();
		if (token == null) return;
		final ok = await ApiService.markShareRead(token, shareId);
		if (ok) {
			_markedRead.add(shareId);
		}
	}

	Future<void> _deleteGeneratedItem(int itemId) async {
		final token = AuthStorage.getToken();
		if (token == null) return;
		final ok = await ApiService.deleteGenerated(token, itemId);
		if (!mounted) return;
		if (ok) {
			setState(() {
				_generated.removeWhere((e) => e['id'] == itemId);
				_suggestionsPerItem.remove(itemId);
				_recipientControllers.remove(itemId);
			});
			ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleted')));
		}
	}

	Future<void> _decryptFromShare(Map<String, dynamic> share) async {
		final qr = share['qr_base64'] as String;
		final key = share['decryption_key'] as String?;
		final id = share['id'] as int?;
		await Navigator.pushNamed(context, '/decrypt', arguments: {
			'qr_base64': qr,
			if (key != null) 'decryption_key': key,
			if (id != null) 'share_id': id,
		});
		// after returning, refresh received list
		_fetchAll();
	}

	Future<void> _searchUsers(int itemId, String query) async {
		if (query.length < 2) {
			setState(() => _suggestionsPerItem[itemId] = []);
			return;
		}
		final token = AuthStorage.getToken();
		if (token == null) return;
		setState(() => _searchingPerItem[itemId] = true);
		try {
			final results = await ApiService.searchUsers(query, token);
			if (!mounted) return;
			setState(() {
				_suggestionsPerItem[itemId] = results ?? [];
				_searchingPerItem[itemId] = false;
			});
		} catch (_) {
			if (!mounted) return;
			setState(() => _searchingPerItem[itemId] = false);
		}
	}

	Widget _buildGeneratedList() {
		if (_generated.isEmpty) {
			return const Center(child: Text('No generated QR codes yet'));
		}
		return ListView.separated(
			itemCount: _generated.length,
			separatorBuilder: (_, __) => const SizedBox(height: 12),
			itemBuilder: (context, index) {
				final item = _generated[index] as Map<String, dynamic>;
				final id = item['id'] as int;
				_recipientControllers.putIfAbsent(id, () => TextEditingController());
				final suggestions = _suggestionsPerItem[id] ?? [];
				final searching = _searchingPerItem[id] ?? false;
				return Card(
					child: Padding(
						padding: const EdgeInsets.all(12),
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Row(
									children: [
										const Icon(Icons.qr_code_2),
										const SizedBox(width: 8),
										Expanded(child: Text('QR Item #$id')),
										IconButton(
											tooltip: 'Delete',
											icon: const Icon(Icons.delete, color: Colors.redAccent),
											onPressed: () => _deleteGeneratedItem(id),
										),
								],
								),
								const SizedBox(height: 12),
								Container(
									padding: const EdgeInsets.all(8),
									decoration: BoxDecoration(
										border: Border.all(color: Colors.grey.shade300),
										borderRadius: BorderRadius.circular(8),
									),
									child: Image.memory(
										base64Decode((item['qr_base64'] as String).split(',').last),
										width: 140,
										height: 140,
										fit: BoxFit.contain,
									),
								),
								const SizedBox(height: 8),
								if (item['decryption_key'] != null) ...[
									Row(children: [
										const Icon(Icons.vpn_key, size: 16),
										const SizedBox(width: 6),
										Expanded(child: Text('Key: ${'*' * (item['decryption_key'] as String).length}', overflow: TextOverflow.ellipsis)),
									]),
								],
								const SizedBox(height: 8),
								Row(
									children: [
										Expanded(
											child: TextField(
												controller: _recipientControllers[id],
												decoration: InputDecoration(
													labelText: 'Recipient username',
													suffixIcon: searching ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : null,
												),
												onChanged: (q) => _searchUsers(id, q),
											),
									),
									const SizedBox(width: 8),
									ElevatedButton(
										onPressed: () => _sendItem(id),
										child: const Text('Send'),
									),
								],
								),
								if (suggestions.isNotEmpty) ...[
									const SizedBox(height: 8),
									Container(
										decoration: BoxDecoration(
											color: Theme.of(context).cardColor,
											borderRadius: BorderRadius.circular(8),
											border: Border.all(color: Colors.grey.shade300),
										),
										child: ListView.builder(
											shrinkWrap: true,
											itemCount: suggestions.length,
											itemBuilder: (context, i) {
												final u = suggestions[i];
												return ListTile(
													leading: CircleAvatar(child: Text((u['username'] as String)[0].toUpperCase())),
													title: Text(u['username'] as String),
													onTap: () {
														_recipientControllers[id]!.text = u['username'] as String;
														setState(() => _suggestionsPerItem[id] = []);
													},
												);
											},
										),
									),
								],
							],
						),
					),
				);
			},
		);
	}

	Widget _buildReceivedList() {
		if (_received.isEmpty) {
			return const Center(child: Text('No received QR codes'));
		}
		return ListView.separated(
			itemCount: _received.length,
			separatorBuilder: (_, __) => const SizedBox(height: 12),
			itemBuilder: (context, index) {
				final s = _received[index] as Map<String, dynamic>;
				final payload = s['payload'] as Map<String, dynamic>?;
				final isRead = (s['is_read'] as bool?) ?? false;
				final shareId = s['id'] as int;
				if (!isRead) {
					_markReadIfNeeded(shareId);
				}
				return Card(
					child: Padding(
						padding: const EdgeInsets.all(12),
						child: Column(
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Row(
									children: [
										const Icon(Icons.inbox),
										const SizedBox(width: 8),
										Expanded(child: Text('From: ${s['sender']}')),
										if (!isRead) Container(margin: const EdgeInsets.only(left: 8), width: 8, height: 8, decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle)),
									],
								),
								const SizedBox(height: 8),
								Container(
									padding: const EdgeInsets.all(8),
									decoration: BoxDecoration(
										border: Border.all(color: Colors.grey.shade300),
										borderRadius: BorderRadius.circular(8),
									),
									child: Image.memory(
										base64Decode((s['qr_base64'] as String).split(',').last),
										width: 140,
										height: 140,
										fit: BoxFit.contain,
									),
								),
								const SizedBox(height: 8),
								if (payload != null) ...[
									Text('QR Data: ${jsonEncode(payload)}', maxLines: 3, overflow: TextOverflow.ellipsis),
								],
								if (s['decryption_key'] != null) ...[
									const SizedBox(height: 6),
									Row(children: [
										const Icon(Icons.vpn_key, size: 16),
										const SizedBox(width: 6),
										Expanded(child: Text('Key: ${'*' * (s['decryption_key'] as String).length}', overflow: TextOverflow.ellipsis)),
									]),
								],
								const SizedBox(height: 8),
								Align(
									alignment: Alignment.centerRight,
									child: ElevatedButton.icon(
										icon: const Icon(Icons.lock_open),
										label: const Text('Decrypt'),
										onPressed: () => _decryptFromShare(s),
									),
								),
							],
						),
					),
				);
			},
		);
	}

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(
				title: const Text('Send & Receive'),
				actions: [
					if (widget.onToggleTheme != null)
						ThemeToggleIconButton(
							isDarkMode: widget.isDarkMode,
							onToggle: widget.onToggleTheme!,
						),
				],
				bottom: TabBar(controller: _tabController, tabs: const [Tab(text: 'Send'), Tab(text: 'Receive')]),
			),
			body: _loading
					? const Center(child: CircularProgressIndicator())
					: TabBarView(
						controller: _tabController,
						children: [
							Padding(padding: const EdgeInsets.all(12), child: _buildGeneratedList()),
							Padding(padding: const EdgeInsets.all(12), child: _buildReceivedList()),
						],
					),
		);
	}
} 