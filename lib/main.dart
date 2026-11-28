import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/auction_wheel_screen.dart';
import 'screens/registration_screen.dart';
import 'screens/roster_screen.dart';
import 'screens/team_squads_screen.dart';
import 'screens/tournament_settings_screen.dart';
import 'services/player_storage_service.dart';
import 'widgets/admin_login_dialog.dart';
import 'widgets/cloud_sync_dialog.dart';
import 'widgets/tournament_manager_dialog.dart';
import 'widgets/tournament_stats_sheet.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const CricketTournamentApp());
}

class CricketTournamentApp extends StatelessWidget {
  final bool? startAsAdmin;
  final bool? startAsSpectator;
  const CricketTournamentApp({
    super.key,
    this.startAsAdmin,
    this.startAsSpectator,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cricket Tournament & Auction',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamilyFallback: const [
          'Noto Color Emoji',
          'Segoe UI Emoji',
          'Apple Color Emoji',
        ],
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F5A38), // Classic Cricket Green
          primary: const Color(0xFF0F5A38),
          secondary: const Color(0xFFD48B00), // Rich Golden Trophy Accent
          surface: Colors.white,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9F8),
        appBarTheme: const AppBarTheme(
          elevation: 0,
          backgroundColor: Color(0xFF0F5A38),
          foregroundColor: Colors.white,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF0F5A38), width: 2),
          ),
        ),
      ),
      home: MainTournamentHome(
        startAsAdmin: startAsAdmin,
        startAsSpectator: startAsSpectator,
      ),
    );
  }
}

class MainTournamentHome extends StatefulWidget {
  final bool? startAsAdmin;
  final bool? startAsSpectator;
  const MainTournamentHome({
    super.key,
    this.startAsAdmin,
    this.startAsSpectator,
  });

  @override
  State<MainTournamentHome> createState() => _MainTournamentHomeState();
}

class _MainTournamentHomeState extends State<MainTournamentHome> {
  int _currentIndex = 0;
  bool _isSpectatorMode = false;
  late final PlayerStorageService _storageService;
  Timer? _liveSyncTimer;

  static Map<String, String> extractUrlParameters() {
    final Map<String, String> result = {};
    if (!kIsWeb) return result;
    try {
      // 1. Regular query parameters before hash fragment
      result.addAll(Uri.base.queryParameters);

      // 2. Fragment query parameters (e.g. #/?tournament=... or #?tournament=...)
      final fragment = Uri.base.fragment;
      if (fragment.isNotEmpty) {
        final qIndex = fragment.indexOf('?');
        if (qIndex != -1 && qIndex < fragment.length - 1) {
          final queryStr = fragment.substring(qIndex + 1);
          final dummy = Uri.parse('http://dummy/?$queryStr');
          dummy.queryParameters.forEach((key, value) {
            result.putIfAbsent(key, () => value);
          });
        }
      }
    } catch (e) {
      debugPrint('Error extracting URL params: $e');
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    final urlParams = extractUrlParameters();
    final urlTournamentId = urlParams['tournament'] ?? urlParams['t'];

    _storageService = PlayerStorageService(initialTournamentIdFromUrl: urlTournamentId);

    if (widget.startAsAdmin != null) {
      _storageService.setAdminLoggedInForTesting(widget.startAsAdmin!);
    }
    if (widget.startAsSpectator != null) {
      _isSpectatorMode = widget.startAsSpectator!;
    } else {
      _isSpectatorMode = _checkUrlForSpectator(urlParams);
    }

    _applyUrlParameters(urlParams);
    _startLiveSyncTimer();
  }

  void _startLiveSyncTimer() {
    _liveSyncTimer?.cancel();
    // Periodically fetch live auction & squad data from Google Database for the active tournament
    _liveSyncTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      if (_storageService.cloudService.config.isConfigured && !_storageService.cloudService.isSyncing) {
        _storageService.pullFromCloud();
      }
    });
  }

  @override
  void dispose() {
    _liveSyncTimer?.cancel();
    super.dispose();
  }

  void _applyUrlParameters(Map<String, String> query) {
    try {
      if (!kIsWeb) return;
      final tId = query['tournament'] ?? query['t'];
      if (tId != null && tId.isNotEmpty) {
        _storageService.switchTournament(tId);
      }

      // Auto-configure cloud sync from URL query parameters (db and room)
      final dbUrl = query['db'];
      final room = query['room'];
      if (dbUrl != null && dbUrl.isNotEmpty) {
        final targetRoom = (room != null && room.isNotEmpty)
            ? room
            : _storageService.getCloudRoomForTournament(tId ?? _storageService.tournament.id);
        _storageService.cloudService.saveConfig(
          _storageService.cloudService.config.copyWith(
            databaseUrl: dbUrl,
            tournamentRoomId: targetRoom,
            autoSyncEnabled: true,
          ),
        ).then((_) {
          _storageService.pullFromCloud(customUrl: dbUrl, customRoom: targetRoom, targetTournamentId: tId);
        });
      } else if (_storageService.cloudService.config.isConfigured) {
        _storageService.pullFromCloud(targetTournamentId: tId);
      }
    } catch (e) {
      debugPrint('Error applying tournament URL params: $e');
    }
  }

  bool _checkUrlForSpectator(Map<String, String> query) {
    try {
      final mode = query['mode']?.toLowerCase();
      final view = query['view']?.toLowerCase();
      final spectator = query['spectator']?.toLowerCase();
      if (mode == 'spectator' || view == 'live' || view == 'squads' || spectator == 'true' || spectator == '1') {
        return true;
      }
    } catch (e) {
      debugPrint('Error inspecting spectator URL params: $e');
    }
    return false;
  }

  void _showAdminLoginDialog() {
    AdminLoginDialog.show(context, _storageService);
  }

  void _confirmLogoutAdmin() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_rounded, color: Color(0xFF0F5A38)),
            SizedBox(width: 8),
            Text('Lock Admin Mode?'),
          ],
        ),
        content: const Text(
          'Locking admin mode will return the app to Player Registration view. You will need your Admin PIN to re-enter organizer tools.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Stay Logged In'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0F5A38),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _storageService.logoutAdmin();
              setState(() => _currentIndex = 0);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Admin mode locked. App is in Player Registration mode.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Lock & Exit'),
          ),
        ],
      ),
    );
  }

  void _copySpectatorLink() {
    final spectatorUrl = _storageService.getShareableSpectatorUrl();
    Clipboard.setData(ClipboardData(text: spectatorUrl));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.link_rounded, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(child: Text('Copied Public Spectator Link:\n$spectatorUrl')),
          ],
        ),
        backgroundColor: const Color(0xFF0F5A38),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showShareTournamentLinksModal() {
    final t = _storageService.tournament;
    final regUrl = _storageService.getShareableRegistrationUrl(t.id);
    final specUrl = _storageService.getShareableSpectatorUrl(t.id);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.share_rounded, color: Color(0xFF0F5A38), size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Share "${t.name}"',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Direct links for player registration and spectator view',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const Divider(height: 24),
            // Registration Link Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0F5A38).withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF0F5A38).withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.how_to_reg_rounded, color: Color(0xFF0F5A38), size: 18),
                      SizedBox(width: 8),
                      Text(
                        'Player Registration Link',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F5A38)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Players opening this link will directly register for "${t.name}".',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Text(
                            regUrl,
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F5A38),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text('Copy', style: TextStyle(fontSize: 12)),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: regUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied Registration Link to clipboard!'),
                              backgroundColor: Color(0xFF0F5A38),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Spectator Link Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.visibility_rounded, color: Colors.amber.shade900, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Public Spectator Stream Link',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.amber.shade900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Spectators can view team squads and the live auction in real-time (read-only).',
                    style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Text(
                            specUrl,
                            style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amber.shade800,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 14),
                        label: const Text('Copy', style: TextStyle(fontSize: 12)),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: specUrl));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Copied Public Spectator Link to clipboard!'),
                              backgroundColor: Color(0xFF0F5A38),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refreshCloudData() async {
    final ok = await _storageService.pullFromCloud();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ok
              ? 'Synced latest live auction data from cloud!'
              : 'Could not connect to cloud. Using current live data.'),
          backgroundColor: ok ? Colors.teal : Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _storageService,
      builder: (context, _) {
        final totalPlayers = _storageService.players.length;
        final isAdmin = _storageService.isAdminLoggedIn;
        final tournament = _storageService.tournament;
        final totalSold = _storageService.teams.fold<int>(0, (sum, t) => sum + t.boughtPlayers.length);

        // --- 1. SPECTATOR MODE VIEW (STRICTLY NON-EDITABLE) ---
        if (_isSpectatorMode) {
          final spectatorScreens = [
            TeamSquadsScreen(storage: _storageService, isSpectator: true),
            AuctionWheelScreen(storage: _storageService, isSpectator: true),
            RosterScreen(
              storage: _storageService,
              onAddNewPlayer: () {},
              onOpenAuctionWheel: () => setState(() => _currentIndex = 1),
            ),
          ];

          return Scaffold(
            appBar: AppBar(
              leading: Padding(
                padding: const EdgeInsets.only(left: 10),
                child: Center(
                  child: _buildAppBarLogo(tournament.logoBase64),
                ),
              ),
              title: InkWell(
                onTap: () => TournamentManagerDialog.show(context, _storageService),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              tournament.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_drop_down, color: Colors.amberAccent, size: 20),
                        ],
                      ),
                      const Text(
                        'Live Spectator Stream • Read-Only',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: Colors.amberAccent, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.emoji_events_outlined),
                  tooltip: 'Switch Tournament',
                  onPressed: () => TournamentManagerDialog.show(context, _storageService),
                ),
                if (_storageService.cloudService.config.isConfigured)
                  IconButton(
                    icon: const Icon(Icons.sync_rounded),
                    tooltip: 'Refresh Live Cloud Feed',
                    onPressed: _refreshCloudData,
                  ),
                IconButton(
                  icon: const Icon(Icons.share_rounded),
                  tooltip: 'Copy Spectator Link',
                  onPressed: _copySpectatorLink,
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white70),
                  icon: const Icon(Icons.exit_to_app_rounded, size: 16),
                  label: const Text('Exit Viewer', style: TextStyle(fontSize: 11)),
                  onPressed: () {
                    setState(() {
                      _isSpectatorMode = false;
                      _currentIndex = 0;
                    });
                  },
                ),
                const SizedBox(width: 6),
              ],
            ),
            body: IndexedStack(
              index: _currentIndex < spectatorScreens.length ? _currentIndex : 0,
              children: spectatorScreens,
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _currentIndex < spectatorScreens.length ? _currentIndex : 0,
              onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
              indicatorColor: const Color(0xFF0F5A38).withValues(alpha: 0.15),
              destinations: [
                NavigationDestination(
                  icon: Badge(
                    label: Text('$totalSold'),
                    isLabelVisible: totalSold > 0,
                    child: const Icon(Icons.groups_outlined),
                  ),
                  selectedIcon: Badge(
                    label: Text('$totalSold'),
                    isLabelVisible: totalSold > 0,
                    child: const Icon(Icons.groups_rounded, color: Color(0xFF0F5A38)),
                  ),
                  label: 'Team Squads',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.sync_rounded),
                  selectedIcon: Icon(Icons.sync_rounded, color: Color(0xFF0F5A38)),
                  label: 'Live Auction',
                ),
                NavigationDestination(
                  icon: Badge(
                    label: Text('$totalPlayers'),
                    isLabelVisible: totalPlayers > 0,
                    child: const Icon(Icons.badge_outlined),
                  ),
                  selectedIcon: Badge(
                    label: Text('$totalPlayers'),
                    isLabelVisible: totalPlayers > 0,
                    child: const Icon(Icons.badge_rounded, color: Color(0xFF0F5A38)),
                  ),
                  label: 'Player Roster',
                ),
              ],
            ),
          );
        }

        // --- 2. ADMIN & PUBLIC REGISTRATION MODES ---
        final screens = [
          RegistrationScreen(
            storage: _storageService,
            onRegistrationSuccess: () {
              if (isAdmin) {
                setState(() => _currentIndex = 1); // Switch to roster tab for admin
              }
            },
          ),
          RosterScreen(
            storage: _storageService,
            onAddNewPlayer: () {
              setState(() => _currentIndex = 0); // Switch to registration tab
            },
            onOpenAuctionWheel: () {
              setState(() => _currentIndex = 2); // Switch to auction wheel tab
            },
          ),
          AuctionWheelScreen(
            storage: _storageService,
          ),
          TeamSquadsScreen(
            storage: _storageService,
            isSpectator: false,
          ),
        ];

        return Scaffold(
          appBar: AppBar(
            leading: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Center(
                child: _buildAppBarLogo(tournament.logoBase64),
              ),
            ),
            title: InkWell(
              onTap: () => TournamentManagerDialog.show(context, _storageService),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            tournament.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_drop_down, color: Colors.amberAccent, size: 20),
                      ],
                    ),
                    Text(
                      isAdmin
                          ? '${tournament.venue} • $totalPlayers Players'
                          : 'Player Registration Portal',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.normal),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              if (!isAdmin) ...[
                if (_storageService.allTournaments.length > 1)
                  IconButton(
                    icon: const Icon(Icons.swap_horiz_rounded),
                    tooltip: 'Switch Tournament',
                    onPressed: () => TournamentManagerDialog.show(context, _storageService),
                  ),
                // Public / Player View: Live Spectator Peek Button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFFFD700),
                      side: const BorderSide(color: Color(0xFFFFD700), width: 1.2),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      visualDensity: VisualDensity.compact,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    icon: const Icon(Icons.visibility_rounded, size: 14),
                    label: const Text('Live Auction & Squads', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11.5)),
                    onPressed: () {
                      setState(() {
                        _isSpectatorMode = true;
                        _currentIndex = 0;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 8),

                // Public / Player View: Admin Login Button
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFD700),
                        foregroundColor: Colors.black87,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        elevation: 1,
                      ),
                      icon: const Icon(Icons.lock_outline_rounded, size: 16, color: Colors.black87),
                      label: const Text(
                        'Admin Login',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 0.3),
                      ),
                      onPressed: _showAdminLoginDialog,
                    ),
                  ),
                ),
              ] else ...[
                // Admin Mode Active Badge & Lock button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: InkWell(
                    onTap: _confirmLogoutAdmin,
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFD700),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shield_rounded, size: 14, color: Colors.black87),
                          SizedBox(width: 4),
                          Text(
                            'ADMIN',
                            style: TextStyle(color: Colors.black87, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                          ),
                          SizedBox(width: 4),
                          Icon(Icons.logout_rounded, size: 14, color: Colors.black87),
                        ],
                      ),
                    ),
                  ),
                ),
                // Tournaments Manager button
                IconButton(
                  icon: const Icon(Icons.emoji_events_rounded),
                  tooltip: 'Tournaments Manager (Switch / Create)',
                  onPressed: () => TournamentManagerDialog.show(context, _storageService),
                ),
                // Share Tournament Links button
                IconButton(
                  icon: const Icon(Icons.share_rounded),
                  tooltip: 'Share Tournament Links',
                  onPressed: _showShareTournamentLinksModal,
                ),
                // Team Squads button
                IconButton(
                  icon: const Icon(Icons.groups_rounded),
                  tooltip: 'Team Squads & Banners',
                  onPressed: () {
                    setState(() => _currentIndex = 3);
                  },
                ),
                // Auction Spinning Wheel button
                IconButton(
                  icon: const Icon(Icons.pie_chart_outline_rounded),
                  tooltip: 'Player Auction Spinning Wheel',
                  onPressed: () {
                    setState(() => _currentIndex = 2);
                  },
                ),
                // Google Cloud Sync button
                IconButton(
                  icon: const Icon(Icons.cloud_sync_rounded),
                  tooltip: 'Google Database & Cloud Sync',
                  onPressed: () => CloudSyncDialog.show(context, _storageService),
                ),
                // Tournament Settings button
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Tournament Details & Logo',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (ctx) => TournamentSettingsScreen(storage: _storageService),
                      ),
                    );
                  },
                ),
                // More settings & organizer tools
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (val) {
                    if (val == 'tournaments') {
                      TournamentManagerDialog.show(context, _storageService);
                    } else if (val == 'share_tournament') {
                      _showShareTournamentLinksModal();
                    } else if (val == 'squads') {
                      setState(() => _currentIndex = 3);
                    } else if (val == 'cloud_sync') {
                      CloudSyncDialog.show(context, _storageService);
                    } else if (val == 'spectator_link') {
                      _copySpectatorLink();
                    } else if (val == 'spectator_preview') {
                      setState(() {
                        _isSpectatorMode = true;
                        _currentIndex = 0;
                      });
                    } else if (val == 'settings') {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (ctx) => TournamentSettingsScreen(storage: _storageService),
                        ),
                      );
                    } else if (val == 'change_pin') {
                      AdminLoginDialog.showChangePin(context, _storageService);
                    } else if (val == 'stats') {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (ctx) => TournamentStatsSheet(storage: _storageService),
                      );
                    } else if (val == 'reset') {
                      _storageService.resetToSampleData();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Sample tournament squad loaded!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    } else if (val == 'clear') {
                      _confirmClearAll();
                    } else if (val == 'about') {
                      _showAboutDialog();
                    } else if (val == 'logout') {
                      _confirmLogoutAdmin();
                    }
                  },
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                      value: 'tournaments',
                      child: Row(
                        children: [
                          Icon(Icons.emoji_events_rounded, size: 20, color: Color(0xFF0F5A38)),
                          SizedBox(width: 10),
                          Text('Manage Tournaments'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'share_tournament',
                      child: Row(
                        children: [
                          Icon(Icons.share_rounded, size: 20, color: Color(0xFF0F5A38)),
                          SizedBox(width: 10),
                          Text('Share Tournament Links'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'squads',
                      child: Row(
                        children: [
                          Icon(Icons.groups_rounded, size: 20, color: Colors.teal),
                          SizedBox(width: 10),
                          Text('Team Squads & Banners'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'cloud_sync',
                      child: Row(
                        children: [
                          Icon(Icons.cloud_sync_rounded, size: 20, color: Colors.blue),
                          SizedBox(width: 10),
                          Text('Google Database & Cloud Sync'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'spectator_link',
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, size: 20, color: Colors.amber),
                          SizedBox(width: 10),
                          Text('Copy Public Spectator Link'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'spectator_preview',
                      child: Row(
                        children: [
                          Icon(Icons.visibility_rounded, size: 20, color: Colors.indigo),
                          SizedBox(width: 10),
                          Text('Preview Spectator View'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'settings',
                      child: Row(
                        children: [
                          Icon(Icons.tune_rounded, size: 20, color: Colors.teal),
                          SizedBox(width: 10),
                          Text('Edit Tournament Info & Logo'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'change_pin',
                      child: Row(
                        children: [
                          Icon(Icons.lock_reset_rounded, size: 20, color: Colors.orange),
                          SizedBox(width: 10),
                          Text('Change Admin PIN'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'stats',
                      child: Row(
                        children: [
                          Icon(Icons.bar_chart, size: 20, color: Colors.teal),
                          SizedBox(width: 10),
                          Text('Jersey & Role Stats'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'reset',
                      child: Row(
                        children: [
                          Icon(Icons.replay_rounded, size: 20, color: Colors.blue),
                          SizedBox(width: 10),
                          Text('Load Sample Squad'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'clear',
                      child: Row(
                        children: [
                          Icon(Icons.delete_sweep_outlined, size: 20, color: Colors.red),
                          SizedBox(width: 10),
                          Text('Clear All Registrations'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'about',
                      child: Row(
                        children: [
                          Icon(Icons.info_outline, size: 20),
                          SizedBox(width: 10),
                          Text('About Tournament Portal'),
                        ],
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem(
                      value: 'logout',
                      child: Row(
                        children: [
                          Icon(Icons.lock_outline, size: 20, color: Colors.redAccent),
                          SizedBox(width: 10),
                          Text('Lock Admin Mode'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          body: isAdmin
              ? IndexedStack(
                  index: _currentIndex < screens.length ? _currentIndex : 0,
                  children: screens,
                )
              : screens[0], // Public Player View: Registration Form only
          bottomNavigationBar: isAdmin
              ? NavigationBar(
                  selectedIndex: _currentIndex < screens.length ? _currentIndex : 0,
                  onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
                  indicatorColor: const Color(0xFF0F5A38).withValues(alpha: 0.15),
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.person_add_outlined),
                      selectedIcon: Icon(Icons.person_add_rounded, color: Color(0xFF0F5A38)),
                      label: 'Registration',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        label: Text('$totalPlayers'),
                        isLabelVisible: totalPlayers > 0,
                        child: const Icon(Icons.groups_outlined),
                      ),
                      selectedIcon: Badge(
                        label: Text('$totalPlayers'),
                        isLabelVisible: totalPlayers > 0,
                        child: const Icon(Icons.groups_rounded, color: Color(0xFF0F5A38)),
                      ),
                      label: 'Squad Roster',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.sync_rounded),
                      selectedIcon: Icon(Icons.sync_rounded, color: Color(0xFF0F5A38)),
                      label: 'Auction Wheel',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        label: Text('$totalSold'),
                        isLabelVisible: totalSold > 0,
                        child: const Icon(Icons.shield_outlined),
                      ),
                      selectedIcon: Badge(
                        label: Text('$totalSold'),
                        isLabelVisible: totalSold > 0,
                        child: const Icon(Icons.shield_rounded, color: Color(0xFF0F5A38)),
                      ),
                      label: 'Team Squads',
                    ),
                  ],
                )
              : null, // Public Player View: No bottom navigation tabs
        );
      },
    );
  }

  void _confirmClearAll() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Clear All Registrations?'),
        content: const Text('This will delete all registered players from the tournament list. This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              _storageService.clearAllPlayers();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('All registrations cleared.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.sports_cricket_rounded, size: 28, color: Color(0xFF0F5A38)),
            SizedBox(width: 10),
            Text('Cricket Tournament', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tournament Player Registration & Kit Order Portal'),
            SizedBox(height: 12),
            Text('Features included:'),
            Text('• Player Name & Photo Upload (Camera / Gallery)'),
            Text('• Hometown / Place & Phone Validation'),
            Text('• Club / Academy Affiliation (Optional)'),
            Text('• Playing Role (Batter, Bowler, Allrounder, WK, Fielder)'),
            Text('• Jersey Size Selection (S, M, L, XL, 2XL, 3XL, Give later)'),
            Text('• Custom Jersey Number with Live Visual Kit Preview'),
            Text('• Full Roster Management, Search, Filters, Stats & Export'),
            Text('• IPL Style Live Auction Wheel with Team Purses & Max Bid'),
            Text('• Team Squads & Customizable Banner Studio (Image & PDF)'),
            Text('• Google Database (Firebase) Cloud Sync & Read-Only Live Link'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBarLogo(String? base64String) {
    if (base64String != null && base64String.isNotEmpty) {
      try {
        final Uint8List bytes = base64Decode(base64String);
        return Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
            image: DecorationImage(
              image: MemoryImage(bytes),
              fit: BoxFit.cover,
            ),
          ),
        );
      } catch (e) {
        debugPrint('AppBar logo error: $e');
      }
    }

    return const Icon(Icons.sports_cricket_rounded, size: 24, color: Color(0xFFFFD700));
  }
}
