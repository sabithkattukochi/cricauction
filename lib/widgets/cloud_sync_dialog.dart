import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/player_storage_service.dart';

class CloudSyncDialog extends StatefulWidget {
  final PlayerStorageService storage;

  const CloudSyncDialog({super.key, required this.storage});

  static Future<void> show(BuildContext context, PlayerStorageService storage) {
    return showDialog(
      context: context,
      builder: (ctx) => CloudSyncDialog(storage: storage),
    );
  }

  @override
  State<CloudSyncDialog> createState() => _CloudSyncDialogState();
}

class _CloudSyncDialogState extends State<CloudSyncDialog> {
  late TextEditingController _urlController;
  late TextEditingController _roomController;
  late bool _autoSync;
  bool _isTesting = false;
  bool _isPushing = false;
  bool _isPulling = false;
  String? _statusMessage;
  bool _statusSuccess = false;

  @override
  void initState() {
    super.initState();
    final config = widget.storage.cloudService.config;
    _urlController = TextEditingController(text: config.databaseUrl);
    _roomController = TextEditingController(text: config.tournamentRoomId);
    _autoSync = config.autoSyncEnabled;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _roomController.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentConfig() async {
    final current = widget.storage.cloudService.config;
    final updated = current.copyWith(
      databaseUrl: _urlController.text.trim(),
      tournamentRoomId: _roomController.text.trim().isNotEmpty ? _roomController.text.trim() : 'cricket_auction_live',
      autoSyncEnabled: _autoSync,
    );
    await widget.storage.cloudService.saveConfig(updated);
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _statusMessage = null;
    });

    await _saveCurrentConfig();
    final result = await widget.storage.cloudService.testConnection(
      customUrl: _urlController.text.trim(),
      customRoom: _roomController.text.trim(),
    );

    if (mounted) {
      setState(() {
        _isTesting = false;
        _statusSuccess = result.success;
        _statusMessage = result.message;
      });
    }
  }

  Future<void> _pushToCloud() async {
    setState(() {
      _isPushing = true;
      _statusMessage = null;
    });

    await _saveCurrentConfig();
    final ok = await widget.storage.pushToCloud();

    if (mounted) {
      setState(() {
        _isPushing = false;
        _statusSuccess = ok;
        _statusMessage = ok
            ? 'Auction data pushed to Google Database successfully!'
            : 'Push failed: ${widget.storage.cloudService.lastError ?? "Check URL"}';
      });
    }
  }

  Future<void> _pullFromCloud() async {
    setState(() {
      _isPulling = true;
      _statusMessage = null;
    });

    await _saveCurrentConfig();
    final ok = await widget.storage.pullFromCloud(
      customUrl: _urlController.text.trim(),
      customRoom: _roomController.text.trim(),
    );

    if (mounted) {
      setState(() {
        _isPulling = false;
        _statusSuccess = ok;
        _statusMessage = ok
            ? 'Live auction data retrieved from Google Database!'
            : 'Pull failed: ${widget.storage.cloudService.lastError ?? "Check URL"}';
      });
    }
  }

  void _copySpectatorLink() {
    _saveCurrentConfig();
    final url = widget.storage.getShareableSpectatorUrl(widget.storage.tournament.id);
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.link_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text('Copied Public Spectator Link:\n$url')),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lastSynced = widget.storage.cloudService.config.lastSyncedAt;
    final lastSyncedStr = lastSynced != null
        ? '${lastSynced.hour.toString().padLeft(2, '0')}:${lastSynced.minute.toString().padLeft(2, '0')}:${lastSynced.second.toString().padLeft(2, '0')}'
        : 'Never';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 660),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.cloud_sync_rounded, color: Color(0xFF0F5A38), size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Google Database & Cloud Sync',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Connect to Google Firebase for live read-only spectators',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  children: [
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                            ? Colors.green.shade50
                            : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                              ? Colors.green.shade300
                              : Colors.amber.shade400,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                                ? Icons.check_circle_rounded
                                : Icons.info_outline_rounded,
                            color: widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                                ? Colors.green.shade700
                                : Colors.amber.shade900,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                                      ? (widget.storage.cloudService.config.databaseUrl.isNotEmpty
                                          ? 'Connected to Google Firebase Realtime Database'
                                          : 'Local Realtime Server Active (Port 8080)')
                                      : 'Database Not Configured Yet',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  widget.storage.cloudService.effectiveDatabaseUrl.isNotEmpty
                                      ? (widget.storage.cloudService.config.databaseUrl.isNotEmpty
                                          ? 'Syncing across all devices and spectators via Firebase.'
                                          : 'Chrome & Edge share the same live database on this computer.')
                                      : 'Chrome and Edge currently have separate browser storage. Paste your Firebase Realtime Database URL below to sync live across devices!',
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Firebase Database URL
                    TextField(
                      controller: _urlController,
                      decoration: InputDecoration(
                        labelText: 'Firebase Database URL *',
                        hintText: 'e.g. https://my-app-default-rtdb.firebaseio.com',
                        prefixIcon: const Icon(Icons.link_rounded),
                        helperText: 'Firebase Console -> Realtime Database URL',
                        helperMaxLines: 2,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Tournament Room ID
                    TextField(
                      controller: _roomController,
                      decoration: InputDecoration(
                        labelText: 'Tournament Room Code *',
                        hintText: 'e.g. premier_league_2026',
                        prefixIcon: const Icon(Icons.tag_rounded),
                        helperText: 'Unique channel code for spectators to join',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Auto Sync switch
                    SwitchListTile.adaptive(
                      title: const Text('Auto-Push on Auction Events', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5)),
                      subtitle: const Text('Automatically updates Firebase whenever a player is sold or updated', style: TextStyle(fontSize: 11)),
                      value: _autoSync,
                      activeColor: const Color(0xFF0F5A38),
                      onChanged: (val) {
                        setState(() => _autoSync = val);
                        _saveCurrentConfig();
                      },
                    ),

                    // Status Message Display
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _statusSuccess ? Colors.green.shade50 : Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _statusSuccess ? Colors.green : Colors.red),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _statusSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                              color: _statusSuccess ? Colors.green : Colors.red,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _statusMessage!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _statusSuccess ? Colors.green.shade900 : Colors.red.shade900,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 14),

                    // Quick Action Buttons
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: _isTesting
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.wifi_protected_setup_rounded, size: 16),
                          label: const Text('Test Connection'),
                          onPressed: _isTesting ? null : _testConnection,
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0F5A38),
                            foregroundColor: Colors.white,
                          ),
                          icon: _isPushing
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.cloud_upload_rounded, size: 16),
                          label: const Text('Push to Cloud'),
                          onPressed: _isPushing ? null : _pushToCloud,
                        ),
                        OutlinedButton.icon(
                          icon: _isPulling
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.cloud_download_rounded, size: 16),
                          label: const Text('Pull from Cloud'),
                          onPressed: _isPulling ? null : _pullFromCloud,
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),
                    // Public Link Sharing Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.visibility_rounded, size: 16, color: Color(0xFF996500)),
                              SizedBox(width: 6),
                              Text(
                                'Public Spectator Link (Non-Editable)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF996500)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Anyone who opens this link sees all live auction squads, player cards, and tables in read-only mode without being able to edit anything.',
                            style: TextStyle(fontSize: 11, color: Colors.black87),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF996500),
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 15),
                            label: const Text('Copy Public Spectator Link'),
                            onPressed: _copySpectatorLink,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    // Quick Instructions
                    const ExpansionTile(
                      title: Text(
                        'How to create a free Google Firebase Database?',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Text(
                            '1. Visit console.firebase.google.com & click "Create Project".\n'
                            '2. Go to "Build" -> "Realtime Database" -> "Create Database".\n'
                            '3. In Rules tab, set: { "rules": { ".read": true, ".write": true } }\n'
                            '4. Copy the URL at the top (e.g. https://xxx-default-rtdb.firebaseio.com) and paste it here!',
                            style: TextStyle(fontSize: 11, color: Colors.black87, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Bottom status bar
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Last Synced: $lastSyncedStr', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5A38),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        _saveCurrentConfig();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
