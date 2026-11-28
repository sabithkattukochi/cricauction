import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/tournament_model.dart';
import '../services/player_storage_service.dart';

class TournamentManagerDialog extends StatefulWidget {
  final PlayerStorageService storage;

  const TournamentManagerDialog({super.key, required this.storage});

  static Future<void> show(BuildContext context, PlayerStorageService storage) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => TournamentManagerDialog(storage: storage),
    );
  }

  @override
  State<TournamentManagerDialog> createState() => _TournamentManagerDialogState();
}

class _TournamentManagerDialogState extends State<TournamentManagerDialog> {
  void _openCreateTournamentSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _CreateTournamentSheet(
        storage: widget.storage,
        onCreated: () => setState(() {}),
      ),
    );
  }

  void _openEditTournamentSheet(TournamentInfo tournament) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _CreateTournamentSheet(
        storage: widget.storage,
        tournamentToEdit: tournament,
        onCreated: () => setState(() {}),
      ),
    );
  }

  void _confirmDeleteTournament(TournamentInfo tournament) {
    if (widget.storage.allTournaments.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete the only remaining tournament.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.delete_forever_rounded, color: Colors.red),
            const SizedBox(width: 8),
            const Text('Delete Tournament?'),
          ],
        ),
        content: Text(
          'Are you sure you want to permanently delete "${tournament.name}"?\n\nAll players, teams, and auction records belonging exclusively to this tournament will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.of(ctx).pop();
              final ok = await widget.storage.deleteTournament(tournament.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(ok ? 'Tournament deleted successfully.' : 'Failed to delete tournament.'),
                    backgroundColor: ok ? Colors.teal : Colors.red,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                setState(() {});
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _copyRegistrationLink(TournamentInfo tournament) {
    final link = widget.storage.getShareableRegistrationUrl(tournament.id);
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.link_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Copied Registration Link for ${tournament.name}:\n$link',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copySpectatorLink(TournamentInfo tournament) {
    final link = widget.storage.getShareableSpectatorUrl(tournament.id);
    Clipboard.setData(ClipboardData(text: link));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.visibility_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Copied Spectator Live Link for ${tournament.name}:\n$link',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final tournaments = widget.storage.allTournaments;
    final activeId = widget.storage.activeTournamentId;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        width: 720,
        constraints: const BoxConstraints(maxHeight: 650),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0F5A38),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.emoji_events_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tournaments Manager',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        Text(
                          'Manage, switch, or launch registration for multiple tournaments',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (widget.storage.isAdminLoggedIn) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFD700),
                        foregroundColor: Colors.black87,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('New Tournament', style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: _openCreateTournamentSheet,
                    ),
                    const SizedBox(width: 6),
                  ],
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Tournament list
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: tournaments.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, idx) {
                  final t = tournaments[idx];
                  final isActive = t.id == activeId;

                  return Container(
                    decoration: BoxDecoration(
                      color: isActive ? Colors.teal.shade50.withValues(alpha: 0.5) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive ? const Color(0xFF0F5A38) : Colors.grey.shade300,
                        width: isActive ? 2 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Tournament Logo / Avatar
                              _buildTournamentAvatar(t),
                              const SizedBox(width: 14),

                              // Info Column
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            t.name,
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                          ),
                                        ),
                                        if (isActive)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF0F5A38),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.check_circle_rounded, color: Colors.white, size: 12),
                                                SizedBox(width: 4),
                                                Text(
                                                  'ACTIVE',
                                                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(Icons.location_on_outlined, size: 13, color: Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            t.venue,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(Icons.calendar_today_outlined, size: 12, color: Colors.grey.shade600),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${_formatDate(t.startDate)}  →  ${_formatDate(t.endDate)}',
                                          style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 12),

                          // Badges Row (Status, Registration open/closed, fee)
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: t.isOpenForRegistration ? Colors.green.shade50 : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: t.isOpenForRegistration ? Colors.green.shade300 : Colors.red.shade300,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      t.isOpenForRegistration ? Icons.how_to_reg_rounded : Icons.lock_clock_rounded,
                                      size: 13,
                                      color: t.isOpenForRegistration ? Colors.green.shade800 : Colors.red.shade800,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      t.isOpenForRegistration ? 'Registrations Open' : 'Registrations Closed',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: t.isOpenForRegistration ? Colors.green.shade900 : Colors.red.shade900,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (t.registrationFee > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade50,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.amber.shade300),
                                  ),
                                  child: Text(
                                    'Fee: ₹${t.registrationFee.toInt()}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.amber.shade900,
                                    ),
                                  ),
                                ),
                              if (t.organizer != null && t.organizer!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    'Org: ${t.organizer}',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 12),
                          const Divider(height: 1),
                          const SizedBox(height: 10),

                          // Action Buttons
                          Row(
                            children: [
                              if (!isActive)
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0F5A38),
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  ),
                                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                                  label: const Text('Switch Here', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                  onPressed: () async {
                                    await widget.storage.switchTournament(t.id);
                                    setState(() {});
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Switched to "${t.name}"!'),
                                          backgroundColor: Colors.teal,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                ),
                              const Spacer(),
                              // Copy Registration Link button
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: const Color(0xFF0F5A38),
                                  side: const BorderSide(color: Color(0xFF0F5A38)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.link_rounded, size: 14),
                                label: const Text('Registration Link', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                onPressed: () => _copyRegistrationLink(t),
                              ),
                              const SizedBox(width: 8),
                              // Copy Spectator Link button
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: Colors.deepPurple,
                                  side: const BorderSide(color: Colors.deepPurple),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.visibility_rounded, size: 14),
                                label: const Text('Spectator Link', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                                onPressed: () => _copySpectatorLink(t),
                              ),
                              const SizedBox(width: 8),
                              if (widget.storage.isAdminLoggedIn) ...[
                                // Edit button
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 20),
                                  tooltip: 'Edit Details',
                                  onPressed: () => _openEditTournamentSheet(t),
                                ),
                                // Delete button
                                if (tournaments.length > 1)
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, size: 20, color: Colors.red),
                                    tooltip: 'Delete Tournament',
                                    onPressed: () => _confirmDeleteTournament(t),
                                  ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTournamentAvatar(TournamentInfo t) {
    if (t.logoBase64 != null && t.logoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(t.logoBase64!);
        return Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF0F5A38), width: 1.5),
            image: DecorationImage(image: MemoryImage(bytes), fit: BoxFit.cover),
          ),
        );
      } catch (_) {}
    }

    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
        border: Border.all(color: const Color(0xFF0F5A38).withValues(alpha: 0.3)),
      ),
      child: const Center(
        child: Text('🏏', style: TextStyle(fontSize: 26)),
      ),
    );
  }
}

class _CreateTournamentSheet extends StatefulWidget {
  final PlayerStorageService storage;
  final TournamentInfo? tournamentToEdit;
  final VoidCallback onCreated;

  const _CreateTournamentSheet({
    required this.storage,
    this.tournamentToEdit,
    required this.onCreated,
  });

  @override
  State<_CreateTournamentSheet> createState() => _CreateTournamentSheetState();
}

class _CreateTournamentSheetState extends State<_CreateTournamentSheet> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _venueController;
  late TextEditingController _organizerController;
  late TextEditingController _contactController;
  late TextEditingController _feeController;
  late TextEditingController _rulesController;
  late TextEditingController _titleSponsorController;

  late DateTime _startDate;
  late DateTime _endDate;
  String? _logoBase64;
  bool _isOpenForRegistration = true;
  bool _isSaving = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final t = widget.tournamentToEdit;
    _nameController = TextEditingController(text: t?.name ?? '');
    _venueController = TextEditingController(text: t?.venue ?? '');
    _organizerController = TextEditingController(text: t?.organizer ?? '');
    _contactController = TextEditingController(text: t?.contactPhone ?? '');
    _feeController = TextEditingController(text: (t?.registrationFee != null && t!.registrationFee > 0) ? t.registrationFee.toInt().toString() : '');
    _rulesController = TextEditingController(text: t?.rules ?? '');
    _titleSponsorController = TextEditingController(text: t?.titleSponsor ?? '');

    final now = DateTime.now();
    _startDate = t?.startDate ?? now.add(const Duration(days: 3));
    _endDate = t?.endDate ?? now.add(const Duration(days: 10));
    _logoBase64 = t?.logoBase64;
    _isOpenForRegistration = t?.isOpenForRegistration ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _venueController.dispose();
    _organizerController.dispose();
    _contactController.dispose();
    _feeController.dispose();
    _rulesController.dispose();
    _titleSponsorController.dispose();
    super.dispose();
  }

  Future<void> _pickLogo(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source, maxWidth: 500, maxHeight: 500, imageQuality: 85);
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() => _logoBase64 = base64Encode(bytes));
      }
    } catch (e) {
      debugPrint('Error picking logo: $e');
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_endDate.isBefore(_startDate)) {
            _endDate = _startDate.add(const Duration(days: 7));
          }
        } else {
          _endDate = picked;
          if (_endDate.isBefore(_startDate)) {
            _startDate = _endDate;
          }
        }
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final fee = double.tryParse(_feeController.text.trim()) ?? 0.0;
    final isEditing = widget.tournamentToEdit != null;

    if (isEditing) {
      final updated = widget.tournamentToEdit!.copyWith(
        name: _nameController.text.trim(),
        venue: _venueController.text.trim(),
        organizer: _organizerController.text.trim().isEmpty ? null : _organizerController.text.trim(),
        contactPhone: _contactController.text.trim().isEmpty ? null : _contactController.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        logoBase64: _logoBase64,
        registrationFee: fee,
        isOpenForRegistration: _isOpenForRegistration,
        rules: _rulesController.text.trim().isEmpty ? null : _rulesController.text.trim(),
        titleSponsor: _titleSponsorController.text.trim().isEmpty ? null : _titleSponsorController.text.trim(),
      );
      await widget.storage.updateTournament(updated);
    } else {
      await widget.storage.createTournament(
        name: _nameController.text.trim(),
        venue: _venueController.text.trim(),
        startDate: _startDate,
        endDate: _endDate,
        organizer: _organizerController.text.trim().isEmpty ? null : _organizerController.text.trim(),
        contactPhone: _contactController.text.trim().isEmpty ? null : _contactController.text.trim(),
        logoBase64: _logoBase64,
        registrationFee: fee,
        isOpenForRegistration: _isOpenForRegistration,
        rules: _rulesController.text.trim().isEmpty ? null : _rulesController.text.trim(),
        titleSponsor: _titleSponsorController.text.trim().isEmpty ? null : _titleSponsorController.text.trim(),
      );
    }

    setState(() => _isSaving = false);
    if (mounted) {
      Navigator.of(context).pop();
      widget.onCreated();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEditing ? 'Tournament details updated!' : 'New tournament created and activated!'),
          backgroundColor: Colors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.tournamentToEdit != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEditing ? 'Edit Tournament Details' : 'Create New Tournament',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Logo Upload Row
              Row(
                children: [
                  GestureDetector(
                    onTap: () => _pickLogo(ImageSource.gallery),
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.shade100,
                        border: Border.all(color: const Color(0xFF0F5A38), width: 1.5),
                        image: _logoBase64 != null
                            ? DecorationImage(image: MemoryImage(base64Decode(_logoBase64!)), fit: BoxFit.cover)
                            : null,
                      ),
                      child: _logoBase64 == null
                          ? const Center(child: Icon(Icons.camera_alt, color: Color(0xFF0F5A38)))
                          : null,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Tournament Logo / Emblem', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 4),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
                          icon: const Icon(Icons.upload, size: 14),
                          label: Text(_logoBase64 != null ? 'Change Logo' : 'Upload Logo', style: const TextStyle(fontSize: 12)),
                          onPressed: () => _pickLogo(ImageSource.gallery),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Name
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Tournament Name *',
                  hintText: 'e.g. Kozhikode Super League 2026',
                  prefixIcon: const Icon(Icons.emoji_events_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Please enter tournament name' : null,
              ),
              const SizedBox(height: 14),

              // Venue
              TextFormField(
                controller: _venueController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Venue / Stadium / City *',
                  hintText: 'e.g. Calicut Corporation Stadium',
                  prefixIcon: const Icon(Icons.place_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                validator: (val) => val == null || val.trim().isEmpty ? 'Please enter venue' : null,
              ),
              const SizedBox(height: 14),

              // Title Sponsor (Optional)
              TextFormField(
                controller: _titleSponsorController,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Title Sponsor / Main Brand (Optional)',
                  hintText: 'e.g. Red Bull, Tata, Dream11',
                  prefixIcon: const Icon(Icons.workspace_premium_outlined, color: Color(0xFFD4AF37)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),

              // Dates Row
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isStart: true),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Start Date',
                          prefixIcon: const Icon(Icons.calendar_today, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(_formatDate(_startDate), style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pickDate(isStart: false),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'End Date',
                          prefixIcon: const Icon(Icons.event_available, size: 18),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Text(_formatDate(_endDate), style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Organizer & Phone
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _organizerController,
                      decoration: InputDecoration(
                        labelText: 'Organizer (Optional)',
                        hintText: 'e.g. KCA District Club',
                        prefixIcon: const Icon(Icons.business_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _contactController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: 'Contact Phone',
                        hintText: 'e.g. 9847123456',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Registration Fee & Registration Status
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _feeController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: 'Entry Fee (₹) (Optional)',
                        hintText: 'e.g. 500 (0 for Free)',
                        prefixIcon: const Icon(Icons.currency_rupee_rounded),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                        dense: true,
                        title: const Text('Registrations Open', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                        value: _isOpenForRegistration,
                        activeColor: const Color(0xFF0F5A38),
                        onChanged: (val) => setState(() => _isOpenForRegistration = val),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Rules
              TextFormField(
                controller: _rulesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Rules / Requirements (Optional)',
                  hintText: 'e.g. Age under 25, White dress code, Carry Aadhaar ID',
                  prefixIcon: const Icon(Icons.rule_folder_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 20),

              // Submit Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0F5A38),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: _isSaving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.check_circle_rounded),
                label: Text(
                  isEditing ? 'SAVE TOURNAMENT CHANGES' : 'CREATE & ACTIVATE TOURNAMENT',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: _isSaving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
