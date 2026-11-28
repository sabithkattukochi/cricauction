import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/tournament_model.dart';
import '../services/player_storage_service.dart';
import '../widgets/admin_login_dialog.dart';
import '../widgets/cloud_sync_dialog.dart';

class TournamentSettingsScreen extends StatefulWidget {
  final PlayerStorageService storage;

  const TournamentSettingsScreen({super.key, required this.storage});

  @override
  State<TournamentSettingsScreen> createState() => _TournamentSettingsScreenState();
}

class _TournamentSettingsScreenState extends State<TournamentSettingsScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _venueController;
  late TextEditingController _organizerController;
  late TextEditingController _contactController;
  late TextEditingController _titleSponsorController;
  late List<TournamentSponsor> _sponsors;

  late DateTime _startDate;
  late DateTime _endDate;
  String? _logoBase64;
  final ImagePicker _picker = ImagePicker();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final t = widget.storage.tournament;
    _nameController = TextEditingController(text: t.name);
    _venueController = TextEditingController(text: t.venue);
    _organizerController = TextEditingController(text: t.organizer ?? '');
    _contactController = TextEditingController(text: t.contactPhone ?? '');
    _titleSponsorController = TextEditingController(text: t.titleSponsor ?? '');
    _sponsors = List<TournamentSponsor>.from(t.sponsors);
    _startDate = t.startDate;
    _endDate = t.endDate;
    _logoBase64 = t.logoBase64;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _venueController.dispose();
    _organizerController.dispose();
    _contactController.dispose();
    _titleSponsorController.dispose();
    super.dispose();
  }

  Future<void> _pickLogo(ImageSource source) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 500,
        maxHeight: 500,
        imageQuality: 85,
      );

      if (file != null) {
        final Uint8List bytes = await file.readAsBytes();
        setState(() {
          _logoBase64 = base64Encode(bytes);
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tournament logo uploaded!'),
              backgroundColor: Colors.teal,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking logo: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not access image: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _showLogoSourceModal() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Upload Tournament Logo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.photo_library_outlined, color: Colors.teal),
                ),
                title: const Text('Choose from Gallery / Files'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickLogo(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.deepOrange.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.camera_alt_outlined, color: Colors.deepOrange),
                ),
                title: const Text('Take Photo with Camera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickLogo(ImageSource.camera);
                },
              ),
              if (_logoBase64 != null) ...[
                const Divider(),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
                  title: const Text('Remove Logo', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _logoBase64 = null);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate({required bool isStartDate}) async {
    final initialDate = isStartDate ? _startDate : _endDate;
    final firstDate = DateTime(2020);
    final lastDate = DateTime(2035);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF0F5A38), // Cricket Green
              onPrimary: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _startDate = picked;
          // Ensure end date is not before start date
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

  void _showAddSponsorDialog() {
    final nameCtrl = TextEditingController();
    String category = 'Associate Sponsor';
    final categories = [
      'Associate Sponsor',
      'Powered By',
      'Co-Sponsor',
      'Beverage Partner',
      'Jersey Partner',
      'Media Partner',
      'Equipment Partner',
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.stars_rounded, color: Color(0xFF0F5A38)),
              SizedBox(width: 8),
              Text('Add Tournament Partner'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Sponsor / Brand Name *',
                  hintText: 'e.g. Puma, Bisleri, Fastrack',
                  prefixIcon: const Icon(Icons.business_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                value: category,
                decoration: InputDecoration(
                  labelText: 'Partner Role / Category',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                items: categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => category = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F5A38),
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isNotEmpty) {
                  setState(() {
                    _sponsors.add(TournamentSponsor(name: name, category: category));
                  });
                  Navigator.of(ctx).pop();
                }
              },
              child: const Text('Add Sponsor'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveTournament() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);

    final updated = widget.storage.tournament.copyWith(
      name: _nameController.text.trim(),
      logoBase64: _logoBase64,
      venue: _venueController.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      organizer: _organizerController.text.trim().isEmpty ? null : _organizerController.text.trim(),
      contactPhone: _contactController.text.trim().isEmpty ? null : _contactController.text.trim(),
      titleSponsor: _titleSponsorController.text.trim().isEmpty ? null : _titleSponsorController.text.trim(),
      sponsors: _sponsors,
    );

    final success = await widget.storage.updateTournament(updated);

    setState(() => _isSaving = false);

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tournament details updated successfully!'),
            backgroundColor: Colors.teal,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to update tournament info.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day.toString().padLeft(2, '0')} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Update Tournament Details'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Logo Upload Card
                    _buildLogoSection(),
                    const SizedBox(height: 24),

                    // Tournament Name
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Tournament Name *',
                        hintText: 'e.g. Kerala Premier League 2026',
                        prefixIcon: const Icon(Icons.emoji_events_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter tournament name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Tournament Venue
                    TextFormField(
                      controller: _venueController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Tournament Venue / Stadium *',
                        hintText: 'e.g. Jawaharlal Nehru International Stadium, Kochi',
                        prefixIcon: const Icon(Icons.stadium_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter tournament venue or ground';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),

                    // Dates Selection Header
                    Row(
                      children: [
                        Icon(Icons.calendar_month_outlined, size: 20, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        const Text(
                          'Tournament Schedule Dates *',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Start and End Date Cards
                    Row(
                      children: [
                        // Start Date
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStartDate: true),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.date_range, size: 16, color: Colors.teal.shade700),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'START DATE',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _formatDate(_startDate),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // End Date
                        Expanded(
                          child: InkWell(
                            onTap: () => _selectDate(isStartDate: false),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.event_available, size: 16, color: Colors.deepOrange.shade700),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'END DATE',
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _formatDate(_endDate),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Organizer details (Optional)
                    TextFormField(
                      controller: _organizerController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Organizer / Association (Optional)',
                        hintText: 'e.g. Kerala Cricket Association',
                        prefixIcon: const Icon(Icons.corporate_fare_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _contactController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Organizer Contact Phone (Optional)',
                        hintText: 'e.g. 9847123456',
                        prefixIcon: const Icon(Icons.phone_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Tournament Sponsors & Title Sponsor Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.6)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFD700).withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.workspace_premium_rounded, color: Color(0xFFB8860B), size: 22),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Tournament Sponsors & Branding', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                    Text('Displayed prominently on banners, squad posters, and PDFs', style: TextStyle(color: Colors.black54, fontSize: 11)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Title Sponsor Field
                          TextFormField(
                            controller: _titleSponsorController,
                            textCapitalization: TextCapitalization.words,
                            decoration: InputDecoration(
                              labelText: 'Title Sponsor / Presenting Partner',
                              hintText: 'e.g. Red Bull, Tata Motors, Dream11',
                              prefixIcon: const Icon(Icons.stars_rounded, color: Color(0xFFD4AF37)),
                              helperText: 'Will show as "[TITLE SPONSOR] PRESENTS [TOURNAMENT NAME]"',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Associate Partners List
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Associate Sponsors & Partners (${_sponsors.length})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFF0F5A38),
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(Icons.add_rounded, size: 18),
                                label: const Text('Add Partner'),
                                onPressed: _showAddSponsorDialog,
                              ),
                            ],
                          ),
                          if (_sponsors.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'No associate partners added yet. Tap "Add Partner" to attach sponsors (e.g. Beverage Partner, Kit Sponsor).',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _sponsors.map((s) {
                                return Chip(
                                  backgroundColor: Colors.white,
                                  side: BorderSide(color: Colors.amber.shade300),
                                  avatar: const Icon(Icons.verified_rounded, size: 16, color: Color(0xFFB8860B)),
                                  label: Text('${s.name} (${s.category})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                                  deleteIcon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
                                  onDeleted: () {
                                    setState(() {
                                      _sponsors.removeWhere((item) => item.id == s.id);
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Admin Security & Passcode Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.admin_panel_settings_rounded, color: Colors.amber.shade900, size: 22),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Admin PIN & Security Control',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                    ),
                                    Text(
                                      'Controls access to Auction Wheel, player edits, and deletions.',
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.key_rounded, size: 16, color: Colors.amber.shade900),
                                  const SizedBox(width: 6),
                                  const Text('Admin PIN: •••• (Protected)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                ],
                              ),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  foregroundColor: const Color(0xFF0F5A38),
                                  side: const BorderSide(color: Color(0xFF0F5A38)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                icon: const Icon(Icons.lock_reset_rounded, size: 16),
                                label: const Text('Change PIN'),
                                onPressed: () => AdminLoginDialog.showChangePin(context, widget.storage),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Google Database & Cloud Sync Section
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.blue.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(Icons.cloud_sync_rounded, color: Colors.blue, size: 20),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Google Database & Live Cloud Sync', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                    Text('Firebase Realtime Database & Public Spectator Link', style: TextStyle(color: Colors.grey, fontSize: 11)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            widget.storage.cloudService.config.isConfigured
                                ? 'Connected to: ${widget.storage.cloudService.config.databaseUrl}'
                                : 'Connect your free Google Firebase Realtime Database to push live auction updates and enable non-editable spectator links.',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade700, height: 1.3),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0F5A38),
                                    foregroundColor: Colors.white,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.settings_ethernet_rounded, size: 16),
                                  label: const Text('Configure Cloud Sync'),
                                  onPressed: () => CloudSyncDialog.show(context, widget.storage),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Save Button
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _isSaving ? null : _saveTournament,
                      child: _isSaving
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.check_circle_outline),
                                SizedBox(width: 8),
                                Text(
                                  'SAVE & UPDATE TOURNAMENT',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 0.5),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogoSection() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Logo thumbnail / avatar
          GestureDetector(
            onTap: _showLogoSourceModal,
            child: Stack(
              children: [
                _buildLogoAvatar(),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tournament Logo',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 4),
                Text(
                  _logoBase64 != null
                      ? 'Custom logo uploaded. Displayed on banner, badges, and export cards.'
                      : 'Upload tournament crest, cup emblem, or club logo from files/camera.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(_logoBase64 != null ? Icons.change_circle_outlined : Icons.upload, size: 16),
                  label: Text(_logoBase64 != null ? 'Change Logo' : 'Upload Logo'),
                  onPressed: _showLogoSourceModal,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoAvatar() {
    if (_logoBase64 != null && _logoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(_logoBase64!);
        return Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.teal.shade700, width: 2.5),
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('Logo decode error: $e');
      }
    }

    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0F5A38).withValues(alpha: 0.1),
        border: Border.all(color: const Color(0xFF0F5A38).withValues(alpha: 0.3), width: 1.5),
      ),
      child: const Center(
        child: Icon(Icons.emoji_events, size: 42, color: Color(0xFF0F5A38)),
      ),
    );
  }
}

extension ElevatedButtonExtension on ButtonStyle {
  Widget build({required Widget child, required VoidCallback? onPressed}) {
    return ElevatedButton(
      style: this,
      onPressed: onPressed,
      child: child,
    );
  }
}

