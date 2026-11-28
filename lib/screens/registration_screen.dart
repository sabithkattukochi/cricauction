import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../models/player_model.dart';
import '../services/contact_launcher_service.dart';
import '../services/player_storage_service.dart';
import '../widgets/image_crop_adjust_dialog.dart';
import '../widgets/player_id_card_dialog.dart';
import '../widgets/tournament_manager_dialog.dart';

class RegistrationScreen extends StatefulWidget {
  final PlayerStorageService storage;
  final Player? initialPlayer; // If editing an existing player
  final VoidCallback? onRegistrationSuccess;

  const RegistrationScreen({
    super.key,
    required this.storage,
    this.initialPlayer,
    this.onRegistrationSuccess,
  });

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _placeController;
  late TextEditingController _phoneController;
  late TextEditingController _clubController;
  late TextEditingController _jerseyNumberController;

  PlayingCategory _selectedCategory = PlayingCategory.allrounder;
  JerseySize _selectedJerseySize = JerseySize.large;

  String? _photoBase64;
  String? _battingStyle = 'Right-hand bat';
  String? _bowlingStyle = 'Right-arm medium';
  bool _includeInAuction = true;

  final ImagePicker _picker = ImagePicker();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final p = widget.initialPlayer;
    _nameController = TextEditingController(text: p?.name ?? '');
    _placeController = TextEditingController(text: p?.place ?? '');
    _phoneController = TextEditingController(text: p?.phoneNumber ?? '');
    _clubController = TextEditingController(text: p?.club ?? '');
    _jerseyNumberController = TextEditingController(text: p?.jerseyNumber ?? '');

    if (p != null) {
      _selectedCategory = p.category;
      _selectedJerseySize = p.jerseySize;
      _photoBase64 = p.photoBase64;
      _battingStyle = p.battingStyle ?? 'Right-hand bat';
      _bowlingStyle = p.bowlingStyle ?? 'Right-arm medium';
      _includeInAuction = widget.storage.isPlayerIncludedInAuction(p.id);
    }

    // Rebuild when jersey number or name changes to update live jersey
    _nameController.addListener(() => setState(() {}));
    _jerseyNumberController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _placeController.dispose();
    _phoneController.dispose();
    _clubController.dispose();
    _jerseyNumberController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 90,
      );

      if (pickedFile != null) {
        final Uint8List rawBytes = await pickedFile.readAsBytes();
        if (!mounted) return;

        // Open interactive Crop, Tilt & Zoom dialog
        final croppedBase64 = await ImageCropAdjustDialog.show(
          context,
          imageBytes: rawBytes,
          title: 'Crop & Adjust Profile Photo',
          isCircle: true,
        );

        if (croppedBase64 != null) {
          setState(() {
            _photoBase64 = croppedBase64;
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Player photo cropped and adjusted successfully!'),
                backgroundColor: Colors.teal,
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 2),
              ),
            );
          }
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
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

  Future<void> _adjustExistingPhoto() async {
    if (_photoBase64 == null) return;
    try {
      final Uint8List bytes = base64Decode(_photoBase64!);
      final croppedBase64 = await ImageCropAdjustDialog.show(
        context,
        imageBytes: bytes,
        title: 'Adjust Photo (Crop, Tilt & Zoom)',
        isCircle: true,
      );
      if (croppedBase64 != null) {
        setState(() {
          _photoBase64 = croppedBase64;
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Photo adjustments applied!'),
              backgroundColor: Colors.teal,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error adjusting existing photo: $e');
    }
  }

  void _showImageSourceDialog() {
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
                'Upload Player Photo',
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
                subtitle: const Text('Pick an image from your device storage'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery);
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
                title: const Text('Take a Photo with Camera'),
                subtitle: const Text('Snap a new picture right now'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              if (_photoBase64 != null) ...[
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
                  title: const Text('Remove Current Photo', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() {
                      _photoBase64 = null;
                    });
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitForm() async {
    final isEditing = widget.initialPlayer != null;
    final tournament = widget.storage.tournament;
    if (!isEditing && !tournament.isOpenForRegistration && !widget.storage.isAdminLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registrations for this tournament are currently closed.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please correct the errors in the form'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final id = isEditing ? widget.initialPlayer!.id : 'player_${DateTime.now().millisecondsSinceEpoch}';

    final player = Player(
      id: id,
      name: _nameController.text.trim(),
      photoBase64: _photoBase64,
      place: _placeController.text.trim(),
      phoneNumber: _phoneController.text.trim(),
      club: _clubController.text.trim().isEmpty ? null : _clubController.text.trim(),
      category: _selectedCategory,
      jerseySize: _selectedJerseySize,
      jerseyNumber: _jerseyNumberController.text.trim(),
      battingStyle: _battingStyle,
      bowlingStyle: _bowlingStyle,
      registeredAt: isEditing ? widget.initialPlayer!.registeredAt : DateTime.now(),
    );

    bool success;
    if (isEditing) {
      success = await widget.storage.updatePlayer(player);
    } else {
      success = await widget.storage.addPlayer(player);
    }

    if (success) {
      await widget.storage.setPlayerAuctionInclusion(player.id, _includeInAuction);
    }

    setState(() => _isSubmitting = false);

    if (mounted) {
      if (success) {
        _showSuccessDialog(player, isEditing);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to save player details. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSuccessDialog(Player player, bool isEditing) {
    final slNo = widget.storage.getPlayerSlNo(player);
    final isAdmin = widget.storage.isAdminLoggedIn;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 54),
            ),
            const SizedBox(height: 16),
            Text(
              isEditing ? 'Player Details Updated!' : 'Registration Successful!',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF0F5A38),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'SL NO. #${slNo.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 13,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              '${player.name} (${player.place}) registered with Jersey #${player.jerseyNumber.isEmpty ? '-' : player.jerseyNumber} (${player.category.label}).',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
            ),
            const SizedBox(height: 16),

            // Contact Player Row (WhatsApp & Call)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.phone_android_rounded, size: 16, color: Colors.teal),
                      const SizedBox(width: 6),
                      Text(
                        '+91 ${player.phoneNumber}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366), // WhatsApp Green
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 1,
                          ),
                          icon: const Icon(Icons.chat_rounded, size: 16),
                          label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          onPressed: () {
                            final msg = ContactLauncherService.formatRegistrationWhatsAppMessage(
                              player: player,
                              slNo: slNo,
                              tournament: widget.storage.tournament,
                            );
                            ContactLauncherService.launchWhatsApp(
                              context: context,
                              phoneNumber: player.phoneNumber,
                              message: msg,
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0F5A38),
                            side: const BorderSide(color: Color(0xFF0F5A38)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.call_rounded, size: 16),
                          label: const Text('Call Player', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          onPressed: () {
                            ContactLauncherService.launchPhoneCall(
                              context: context,
                              phoneNumber: player.phoneNumber,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // View Official Player ID Card Pass button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F5A38),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.badge_outlined, size: 20),
              label: const Text('View Official Player ID Pass', style: TextStyle(fontWeight: FontWeight.bold)),
              onPressed: () {
                Navigator.of(ctx).pop();
                if (isEditing) {
                  Navigator.of(context).pop();
                } else {
                  _resetForm();
                }
                showDialog(
                  context: context,
                  builder: (_) => PlayerIdCardDialog(
                    player: player,
                    slNo: slNo,
                    tournament: widget.storage.tournament,
                  ),
                );
              },
            ),

            const SizedBox(height: 10),

            if (isEditing)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).pop();
                },
                child: const Text('Back to Roster'),
              )
            else if (isAdmin)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _resetForm();
                  widget.onRegistrationSuccess?.call();
                },
                child: const Text('View in Squad Roster'),
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.person_add_alt, size: 18),
                label: const Text('Register Another Player'),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _resetForm();
                },
              ),
          ],
        ),
      ),
    );
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _nameController.clear();
    _placeController.clear();
    _phoneController.clear();
    _clubController.clear();
    _jerseyNumberController.clear();
    setState(() {
      _photoBase64 = null;
      _selectedCategory = PlayingCategory.allrounder;
      _selectedJerseySize = JerseySize.large;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.initialPlayer != null;
    final isRegClosed = !isEditing && !widget.storage.tournament.isOpenForRegistration && !widget.storage.isAdminLoggedIn;

    return Scaffold(
      appBar: isEditing
          ? AppBar(
              title: const Text('Edit Player Details'),
            )
          : null,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Hero Banner
                    _buildHeroHeader(isEditing),
                    const SizedBox(height: 20),

                    // Section 1: Player Photo Upload
                    _buildPhotoUploadSection(),
                    const SizedBox(height: 24),

                    // Section 2: Personal & Contact Information
                    _buildSectionHeader(
                      title: 'Player Information',
                      subtitle: 'Basic contact and location credentials',
                      icon: Icons.person_outline,
                    ),
                    const SizedBox(height: 14),

                    // Player Name Field
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Player Full Name *',
                        hintText: 'e.g. Sanju Samson',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter player name';
                        }
                        if (value.trim().length < 2) {
                          return 'Name must be at least 2 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Player Place Field
                    TextFormField(
                      controller: _placeController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Player Place / City *',
                        hintText: 'e.g. Kozhikode, Kochi, Wayanad',
                        prefixIcon: const Icon(Icons.location_on),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter player hometown or place';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Phone Number Field
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Phone Number (10 Digits) *',
                        hintText: 'e.g. 9847123456',
                        prefixIcon: const Icon(Icons.phone),
                        prefixText: '+91 ',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter phone number';
                        }
                        if (value.trim().length != 10) {
                          return 'Please enter a valid 10-digit mobile number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // Club (Optional) Field
                    TextFormField(
                      controller: _clubController,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: 'Club / Academy / Team (Optional)',
                        hintText: 'e.g. Phoenix Cricket Club',
                        prefixIcon: const Icon(Icons.shield_outlined),
                        suffixIcon: const Tooltip(
                          message: 'Optional: leave blank if independent',
                          child: Icon(Icons.info_outline, size: 18),
                        ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 28),

                    // Section 3: Playing Category
                    _buildSectionHeader(
                      title: 'Playing Category *',
                      subtitle: 'Select role: Batter, Bowler, Allrounder, WK, Fielder',
                      icon: Icons.sports_cricket,
                    ),
                    const SizedBox(height: 12),
                    _buildCategorySelector(),
                    const SizedBox(height: 28),

                    // Section 4: Jersey Details
                    _buildSectionHeader(
                      title: 'Tournament Jersey Kit',
                      subtitle: 'Choose jersey size and custom kit number',
                      icon: Icons.checkroom,
                    ),
                    const SizedBox(height: 14),

                    // Jersey Number Field (String)
                    TextFormField(
                      controller: _jerseyNumberController,
                      keyboardType: TextInputType.text,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(4),
                      ],
                      decoration: InputDecoration(
                        labelText: 'Jersey Number (String / Digits) *',
                        hintText: 'e.g. 7, 18, 45, 99, 07',
                        prefixIcon: const Icon(Icons.numbers),
                        helperText: 'Displayed in bold sport typography on kit',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter jersey number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),

                    // Jersey Size Selector
                    const Text(
                      'Jersey Size (Select One) *',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    _buildJerseySizeSelector(),
                    const SizedBox(height: 24),

                    // Section 5: Cricket Specialty Styles (Bonus)
                    _buildStylesSection(),
                    const SizedBox(height: 24),

                    // Section: Auction Pool Inclusion Status (Admin & Edit Only)
                    if (widget.storage.isAdminLoggedIn || isEditing) ...[
                      Container(
                        decoration: BoxDecoration(
                          color: _includeInAuction ? Colors.teal.shade50 : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _includeInAuction ? Colors.teal.shade300 : Colors.amber.shade300,
                            width: 1.2,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: SwitchListTile(
                            value: _includeInAuction,
                            activeThumbColor: const Color(0xFF0F5A38),
                            activeTrackColor: const Color(0xFF0F5A38).withValues(alpha: 0.5),
                            secondary: Icon(
                              _includeInAuction ? Icons.how_to_vote_rounded : Icons.block_rounded,
                              color: _includeInAuction ? const Color(0xFF0F5A38) : Colors.amber.shade900,
                            ),
                            title: Text(
                              _includeInAuction ? 'Included in Auction Pool' : 'Unselected / Excluded from Auction',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: _includeInAuction ? Colors.teal.shade900 : Colors.amber.shade900,
                              ),
                            ),
                            subtitle: Text(
                              _includeInAuction
                                  ? 'This player will be spun on the auction wheel'
                                  : 'This player will NOT be spun on the auction wheel',
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                            ),
                            onChanged: (val) => setState(() => _includeInAuction = val),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                    ] else ...[
                      const SizedBox(height: 12),
                    ],

                    // Submit Button
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isRegClosed ? Colors.grey.shade400 : theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        elevation: isRegClosed ? 0 : 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: (_isSubmitting || isRegClosed) ? null : _submitForm,
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(isRegClosed
                                    ? Icons.lock_outline_rounded
                                    : (isEditing ? Icons.save_rounded : Icons.app_registration_rounded)),
                                const SizedBox(width: 10),
                                Text(
                                  isRegClosed
                                      ? 'REGISTRATIONS CLOSED'
                                      : (isEditing ? 'UPDATE PLAYER PROFILE' : 'COMPLETE REGISTRATION'),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(bool isEditing) {
    final tournament = widget.storage.tournament;
    final slNo = isEditing && widget.initialPlayer != null ? widget.storage.getPlayerSlNo(widget.initialPlayer!) : widget.storage.players.length + 1;
    final isOpen = tournament.isOpenForRegistration;
    final hasMultipleTournaments = widget.storage.allTournaments.length > 1;
    final hasOrganizer = tournament.organizer?.isNotEmpty ?? false;
    final hasRules = tournament.rules?.isNotEmpty ?? false;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF0F5A38),
                Color(0xFF062B1A),
              ],
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F5A38).withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tournament Logo or Cricket Icon
                  _buildTournamentLogoThumb(tournament.logoBase64),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFD700),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                isEditing ? 'EDITING SL NO. #$slNo' : 'REGISTERING SL NO. #$slNo',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: isOpen ? Colors.teal.shade700 : Colors.red.shade700,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isOpen ? Icons.check_circle_rounded : Icons.lock_rounded,
                                    size: 10,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    isOpen ? 'REGISTRATION OPEN' : 'REGISTRATION CLOSED',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (tournament.registrationFee > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'FEE: \u20B9${tournament.registrationFee.toInt()}',
                                  style: TextStyle(
                                    color: Colors.amber.shade900,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          tournament.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${tournament.venue} • ${_formatBannerDate(tournament.startDate)} - ${_formatBannerDate(tournament.endDate)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hasOrganizer || hasRules || hasMultipleTournaments) ...[
                const SizedBox(height: 12),
                const Divider(color: Colors.white24, height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (hasOrganizer)
                      Expanded(
                        child: Text(
                          'By: ${tournament.organizer}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    if (hasRules)
                      InkWell(
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              title: Row(
                                children: [
                                  const Icon(Icons.gavel_rounded, color: Color(0xFF0F5A38)),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text('${tournament.name} Rules')),
                                ],
                              ),
                              content: SingleChildScrollView(
                                child: Text(
                                  tournament.rules ?? '',
                                  style: const TextStyle(fontSize: 13, height: 1.5),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(ctx).pop(),
                                  child: const Text('Close'),
                                ),
                              ],
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.rule_rounded, size: 14, color: Color(0xFFFFD700)),
                              SizedBox(width: 4),
                              Text(
                                'View Rules',
                                style: TextStyle(color: Color(0xFFFFD700), fontSize: 11.5, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (hasMultipleTournaments) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => TournamentManagerDialog.show(context, widget.storage),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const [
                              Icon(Icons.swap_horiz_rounded, size: 14, color: Colors.white),
                              SizedBox(width: 4),
                              Text(
                                'Switch',
                                style: TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        if (!isOpen && !isEditing)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.red.shade900,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Player registrations for this tournament are currently closed by the organizer.',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _formatBannerDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]}';
  }

  Widget _buildTournamentLogoThumb(String? base64String) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 2),
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('Logo thumbnail error: $e');
      }
    }

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFFFD700).withValues(alpha: 0.2),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
      ),
      child: const Icon(
        Icons.sports_cricket_rounded,
        color: Color(0xFFFFD700),
        size: 26,
      ),
    );
  }

  Widget _buildPhotoUploadSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Photo Display / Avatar
          GestureDetector(
            onTap: _showImageSourceDialog,
            child: Stack(
              children: [
                _buildPhotoThumbnail(),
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

          // Upload CTA Text
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Player Photo Upload',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  _photoBase64 != null
                      ? 'Photo attached. Tap image to change or remove.'
                      : 'Attach a player portrait from gallery or camera for ID card & roster.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: Icon(_photoBase64 != null ? Icons.change_circle_outlined : Icons.upload_file, size: 16),
                      label: Text(_photoBase64 != null ? 'Change Photo' : 'Upload Photo'),
                      onPressed: _showImageSourceDialog,
                    ),
                    if (_photoBase64 != null) ...[
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: const Color(0xFFD48B00),
                          side: const BorderSide(color: Color(0xFFD48B00)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.crop_rotate_rounded, size: 16),
                        label: const Text('Crop / Tilt / Zoom'),
                        onPressed: _adjustExistingPhoto,
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                        tooltip: 'Remove Photo',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => setState(() => _photoBase64 = null),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoThumbnail() {
    if (_photoBase64 != null && _photoBase64!.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(_photoBase64!);
        return Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.teal, width: 2.5),
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('Thumbnail error: $e');
      }
    }

    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.teal.shade50,
        border: Border.all(color: Colors.teal.shade200, width: 1.5),
      ),
      child: Center(
        child: Icon(Icons.account_circle, size: 54, color: Colors.teal.shade300),
      ),
    );
  }

  Widget _buildCategorySelector() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildCategoryChip(PlayingCategory.batter)),
            const SizedBox(width: 8),
            Expanded(child: _buildCategoryChip(PlayingCategory.bowler)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _buildCategoryChip(PlayingCategory.allrounder)),
            const SizedBox(width: 8),
            Expanded(child: _buildCategoryChip(PlayingCategory.wk)),
          ],
        ),
        const SizedBox(height: 8),
        _buildCategoryChip(PlayingCategory.fielder),
      ],
    );
  }

  Widget _buildCategoryChip(PlayingCategory category) {
    final isSelected = _selectedCategory == category;
    final color = category.color;

    return InkWell(
      onTap: () => setState(() => _selectedCategory = category),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.shade700 : color.shade50.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color.shade900 : color.shade200,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              category.icon,
              style: const TextStyle(
                fontSize: 22,
                fontFamilyFallback: kEmojiFontFallback,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              category.label,
              style: TextStyle(
                color: isSelected ? Colors.white : color.shade900,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                fontSize: 14,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check_circle, size: 16, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildJerseySizeSelector() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: JerseySize.values.map((size) {
        final isSelected = _selectedJerseySize == size;
        return ChoiceChip(
          label: Text(
            '${size.label} (${size.shortCode})',
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              color: isSelected ? Colors.white : Colors.black87,
            ),
          ),
          selected: isSelected,
          selectedColor: Colors.teal.shade800,
          backgroundColor: Colors.grey.shade100,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          onSelected: (selected) {
            if (selected) {
              setState(() => _selectedJerseySize = size);
            }
          },
        );
      }).toList(),
    );
  }

  Widget _buildStylesSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sports_outlined, size: 18, color: Colors.teal.shade800),
              const SizedBox(width: 8),
              const Text(
                'Playing Styles (Match Details)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _battingStyle,
            decoration: InputDecoration(
              labelText: 'Batting Hand',
              prefixIcon: const Icon(Icons.sports_cricket_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: Colors.white,
            ),
            items: const [
              DropdownMenuItem(value: 'Right-hand bat', child: Text('Right-hand bat')),
              DropdownMenuItem(value: 'Left-hand bat', child: Text('Left-hand bat')),
            ],
            onChanged: (val) => setState(() => _battingStyle = val),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _bowlingStyle,
            decoration: InputDecoration(
              labelText: 'Bowling Arm & Style',
              prefixIcon: const Icon(Icons.sports_baseball_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              filled: true,
              fillColor: Colors.white,
            ),
            items: const [
              DropdownMenuItem(value: 'Right-arm fast', child: Text('Right-arm fast')),
              DropdownMenuItem(value: 'Right-arm medium', child: Text('Right-arm medium')),
              DropdownMenuItem(value: 'Right-arm spin (Off/Leg)', child: Text('Right-arm spin')),
              DropdownMenuItem(value: 'Left-arm fast', child: Text('Left-arm fast')),
              DropdownMenuItem(value: 'Left-arm orthodox spin', child: Text('Left-arm spin')),
              DropdownMenuItem(value: 'Non-bowler', child: Text('Non-bowler')),
            ],
            onChanged: (val) => setState(() => _bowlingStyle = val),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.teal.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.teal.shade800, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
