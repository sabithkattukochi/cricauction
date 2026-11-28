import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/team_auction_model.dart';
import '../services/player_storage_service.dart';
import 'image_crop_adjust_dialog.dart';

class TeamManagementDialog extends StatefulWidget {
  final PlayerStorageService storage;
  final AuctionTeam? initialEditTeam;

  const TeamManagementDialog({super.key, required this.storage, this.initialEditTeam});

  static Future<void> show(BuildContext context, PlayerStorageService storage, {AuctionTeam? initialEditTeam}) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => TeamManagementDialog(storage: storage, initialEditTeam: initialEditTeam),
    );
  }

  @override
  State<TeamManagementDialog> createState() => _TeamManagementDialogState();
}

class _TeamManagementDialogState extends State<TeamManagementDialog> {
  @override
  void initState() {
    super.initState();
    if (widget.initialEditTeam != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openAddOrEditTeamDialog(team: widget.initialEditTeam);
      });
    }
  }

  void _openAddOrEditTeamDialog({AuctionTeam? team}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _AddOrEditTeamFormDialog(
        storage: widget.storage,
        teamToEdit: team,
      ),
    );
  }

  void _confirmDeleteTeam(AuctionTeam team) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text('Delete ${team.name}?'),
          ],
        ),
        content: Text(
          team.boughtPlayers.isNotEmpty
              ? 'This team has ${team.boughtPlayers.length} drafted players. Deleting this team will return all its drafted players back to the available pool.'
              : 'Are you sure you want to remove ${team.name} from this tournament?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () {
              widget.storage.deleteAuctionTeam(team.id);
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Team "${team.name}" deleted.'),
                  backgroundColor: Colors.redAccent,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Delete Team'),
          ),
        ],
      ),
    );
  }

  Widget _buildTeamLogo(String? logoBase64, String shortCode, String name, {double size = 42}) {
    if (logoBase64 != null && logoBase64.isNotEmpty) {
      try {
        final bytes = base64Decode(logoBase64);
        return ClipRRect(
          borderRadius: BorderRadius.circular(size / 2),
          child: Image.memory(bytes, width: size, height: size, fit: BoxFit.cover),
        );
      } catch (_) {}
    }
    final initials = shortCode.isNotEmpty
        ? shortCode
        : name.split(' ').map((e) => e.isNotEmpty ? e[0] : '').take(2).join().toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0F5A38),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFD48B00), width: 1.5),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: size * 0.36,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.storage,
      builder: (context, _) {
        final teams = widget.storage.teams;

        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title & Top Action
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.shield_rounded, color: Color(0xFF0F5A38), size: 24),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Manage Teams & Franchises',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${teams.length} Teams Configured for Auction',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Add Team Action Card
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TOURNAMENT FRANCHISES',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F5A38),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add New Team'),
                        onPressed: () => _openAddOrEditTeamDialog(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  // Teams List
                  Expanded(
                    child: teams.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.groups_outlined, size: 54, color: Colors.grey),
                                const SizedBox(height: 10),
                                const Text('No teams added yet', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                const SizedBox(height: 4),
                                const Text('Add teams to configure budgets and start bidding', style: TextStyle(color: Colors.grey, fontSize: 12)),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0F5A38), foregroundColor: Colors.white),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Add First Team'),
                                  onPressed: () => _openAddOrEditTeamDialog(),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: teams.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final team = teams[index];
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.grey.shade200),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _buildTeamLogo(team.logoBase64, team.shortCode ?? '', team.name, size: 48),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  team.name,
                                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (team.shortCode != null && team.shortCode!.isNotEmpty) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.shade200,
                                                    borderRadius: BorderRadius.circular(6),
                                                  ),
                                                  child: Text(
                                                    team.shortCode!,
                                                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.black87),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          // Owner & Icon player tags
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 4,
                                            children: [
                                              if (team.ownerName != null && team.ownerName!.isNotEmpty)
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.person_pin_rounded, size: 13, color: Color(0xFFD48B00)),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      'Owner: ${team.ownerName}',
                                                      style: TextStyle(fontSize: 11.5, color: Colors.grey.shade800),
                                                    ),
                                                  ],
                                                ),
                                              if (team.iconPlayer != null && team.iconPlayer!.isNotEmpty)
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.star_rounded, size: 13, color: Colors.deepOrange),
                                                    const SizedBox(width: 4),
                                                    Text(
                                                      'Icon: ${team.iconPlayer}',
                                                      style: const TextStyle(fontSize: 11.5, color: Colors.deepOrange, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          // Financials & Slots
                                          Text(
                                            'Purse: ₹${team.totalPurse.toInt()} • Spent: ₹${team.totalSpent.toInt()} • Balance: ₹${team.balance.toInt()} • Slots: ${team.slotsRemaining}/${team.requiredPlayers}',
                                            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.blue),
                                          tooltip: 'Edit Team',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => _openAddOrEditTeamDialog(team: team),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                          tooltip: 'Delete Team',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => _confirmDeleteTeam(team),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),

                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AddOrEditTeamFormDialog extends StatefulWidget {
  final PlayerStorageService storage;
  final AuctionTeam? teamToEdit;

  const _AddOrEditTeamFormDialog({required this.storage, this.teamToEdit});

  @override
  State<_AddOrEditTeamFormDialog> createState() => _AddOrEditTeamFormDialogState();
}

class _AddOrEditTeamFormDialogState extends State<_AddOrEditTeamFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _ownerController;
  late TextEditingController _iconPlayerController;
  late TextEditingController _shortCodeController;
  late TextEditingController _purseController;
  late TextEditingController _slotsController;
  late TextEditingController _minBidController;
  String? _logoBase64;
  final ImagePicker _picker = ImagePicker();

  bool get isEditing => widget.teamToEdit != null;

  @override
  void initState() {
    super.initState();
    final t = widget.teamToEdit;
    _nameController = TextEditingController(text: t?.name ?? '');
    _ownerController = TextEditingController(text: t?.ownerName ?? '');
    _iconPlayerController = TextEditingController(text: t?.iconPlayer ?? '');
    _shortCodeController = TextEditingController(text: t?.shortCode ?? '');
    _purseController = TextEditingController(text: (t?.totalPurse ?? 100000.0).toInt().toString());
    _slotsController = TextEditingController(text: (t?.requiredPlayers ?? 11).toString());
    _minBidController = TextEditingController(text: (t?.minBasePrice ?? 1000.0).toInt().toString());
    _logoBase64 = t?.logoBase64;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ownerController.dispose();
    _iconPlayerController.dispose();
    _shortCodeController.dispose();
    _purseController.dispose();
    _slotsController.dispose();
    _minBidController.dispose();
    super.dispose();
  }

  Future<void> _pickAndCropLogo() async {
    try {
      final XFile? file = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 800, maxHeight: 800);
      if (file != null) {
        final Uint8List rawBytes = await file.readAsBytes();
        if (!mounted) return;
        final croppedBase64 = await ImageCropAdjustDialog.show(
          context,
          imageBytes: rawBytes,
          title: 'Crop & Adjust Team Logo',
          isCircle: true,
        );
        if (croppedBase64 != null) {
          setState(() => _logoBase64 = croppedBase64);
        }
      }
    } catch (e) {
      debugPrint('Error picking logo: $e');
    }
  }

  Future<void> _saveTeam() async {
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final owner = _ownerController.text.trim();
    final iconPlayer = _iconPlayerController.text.trim();
    final shortCode = _shortCodeController.text.trim().toUpperCase();
    final purse = double.tryParse(_purseController.text.trim()) ?? 100000.0;
    final slots = int.tryParse(_slotsController.text.trim()) ?? 11;
    final minBid = double.tryParse(_minBidController.text.trim()) ?? 1000.0;

    if (isEditing) {
      final updated = widget.teamToEdit!.copyWith(
        name: name,
        ownerName: owner.isNotEmpty ? owner : null,
        iconPlayer: iconPlayer.isNotEmpty ? iconPlayer : null,
        shortCode: shortCode.isNotEmpty ? shortCode : null,
        logoBase64: _logoBase64,
        totalPurse: purse,
        requiredPlayers: slots,
        minBasePrice: minBid,
      );
      await widget.storage.updateAuctionTeam(updated);
    } else {
      await widget.storage.addAuctionTeam(
        name: name,
        ownerName: owner.isNotEmpty ? owner : null,
        iconPlayer: iconPlayer.isNotEmpty ? iconPlayer : null,
        shortCode: shortCode.isNotEmpty ? shortCode : null,
        logoBase64: _logoBase64,
        totalPurse: purse,
        requiredPlayers: slots,
        minBasePrice: minBid,
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEditing ? 'Updated team "$name"' : 'Added new team "$name"'),
          backgroundColor: const Color(0xFF0F5A38),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEditing ? 'Edit Team Details' : 'Add New Team',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    children: [
                      // Logo Picker with Crop/Tilt/Zoom
                      Center(
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _pickAndCropLogo,
                              child: Stack(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 74,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: const Color(0xFF0F5A38), width: 2),
                                    ),
                                    child: _logoBase64 != null
                                        ? ClipOval(
                                            child: Image.memory(base64Decode(_logoBase64!), fit: BoxFit.cover),
                                          )
                                        : const Icon(Icons.add_photo_alternate_rounded, size: 30, color: Color(0xFF0F5A38)),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFD48B00),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.crop_rotate_rounded, size: 14, color: Colors.white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TextButton.icon(
                                  icon: const Icon(Icons.crop_rotate_rounded, size: 14),
                                  label: Text(_logoBase64 != null ? 'Change & Crop Logo' : 'Upload & Crop Logo', style: const TextStyle(fontSize: 12)),
                                  onPressed: _pickAndCropLogo,
                                ),
                                if (_logoBase64 != null)
                                  TextButton(
                                    onPressed: () => setState(() => _logoBase64 = null),
                                    child: const Text('Remove', style: TextStyle(color: Colors.red, fontSize: 12)),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Team Name & Short Code
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                labelText: 'Team Name *',
                                hintText: 'e.g. Malabar Kings',
                                prefixIcon: Icon(Icons.groups_rounded),
                              ),
                              validator: (val) => val == null || val.trim().isEmpty ? 'Enter team name' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 1,
                            child: TextFormField(
                              controller: _shortCodeController,
                              textCapitalization: TextCapitalization.characters,
                              maxLength: 4,
                              decoration: const InputDecoration(
                                labelText: 'Code',
                                hintText: 'MK',
                                counterText: '',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Owner / Franchise
                      TextFormField(
                        controller: _ownerController,
                        decoration: const InputDecoration(
                          labelText: 'Owner / Management (Optional)',
                          hintText: 'e.g. John Doe / ABC Ventures',
                          prefixIcon: Icon(Icons.person_pin_rounded),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Icon Player
                      TextFormField(
                        controller: _iconPlayerController,
                        decoration: const InputDecoration(
                          labelText: 'Icon Player (Optional)',
                          hintText: 'e.g. Sanju Samson',
                          prefixIcon: Icon(Icons.star_rounded, color: Colors.deepOrange),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Financial & Slot Configuration
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _purseController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Total Purse (₹) *',
                                prefixText: '₹',
                              ),
                              validator: (val) => val == null || double.tryParse(val.trim()) == null ? 'Valid amount' : null,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: _slotsController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Squad Slots *',
                                suffixText: 'players',
                              ),
                              validator: (val) => val == null || int.tryParse(val.trim()) == null ? 'Valid count' : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _minBidController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Minimum Base Price (₹) *',
                          prefixText: '₹',
                          helperText: 'Default starting bid reserve for empty slots',
                        ),
                        validator: (val) => val == null || double.tryParse(val.trim()) == null ? 'Valid min bid' : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5A38),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _saveTeam,
                      child: Text(isEditing ? 'Save Changes' : 'Create Team'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
