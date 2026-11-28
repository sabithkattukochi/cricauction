import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cricket_registration/main.dart';
import 'package:cricket_registration/models/player_model.dart';
import 'package:cricket_registration/models/team_auction_model.dart';
import 'package:cricket_registration/models/auction_display_settings.dart';
import 'package:cricket_registration/models/squad_banner_settings.dart';
import 'package:cricket_registration/models/tournament_model.dart';
import 'package:cricket_registration/services/cloud_database_service.dart';
import 'package:cricket_registration/services/pdf_generator_service.dart';
import 'package:cricket_registration/services/player_storage_service.dart';
import 'package:cricket_registration/services/contact_launcher_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Player & Auction Storage Logic Tests', () {
    test('Sl No calculation is 1-indexed and stable', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      expect(storage.players.isNotEmpty, isTrue);
      final firstPlayer = storage.players.first;
      expect(storage.getPlayerSlNo(firstPlayer), 1);
    });

    test('Add, edit, delete player updates storage correctly', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      final initialCount = storage.players.length;

      // Add Player
      final newPlayer = Player(
        id: 'test_player_99',
        name: 'Virender Sehwag',
        place: 'Najafgarh',
        phoneNumber: '9876543210',
        club: 'Delhi Daredevils',
        category: PlayingCategory.batter,
        jerseySize: JerseySize.xl,
        jerseyNumber: '44',
      );

      await storage.addPlayer(newPlayer);
      expect(storage.players.length, initialCount + 1);
      expect(storage.players.last.name, 'Virender Sehwag');
      expect(storage.getPlayerSlNo(newPlayer), initialCount + 1);

      // Edit Player
      final updatedPlayer = newPlayer.copyWith(name: 'V. Sehwag', place: 'Delhi');
      await storage.updatePlayer(updatedPlayer);
      expect(storage.players.last.name, 'V. Sehwag');
      expect(storage.players.last.place, 'Delhi');

      // Delete Player
      await storage.deletePlayer(newPlayer.id);
      expect(storage.players.length, initialCount);
    });

    test('Auction Team purse and Max Bid Allowed formula calculation', () {
      final team = AuctionTeam(
        id: 'team_test',
        name: 'Kochi Tuskers',
        totalPurse: 100000.0,
        requiredPlayers: 5,
        minBasePrice: 1000.0,
      );

      // 0 players bought -> 5 slots remaining
      // Max Bid = 100000 - ((5 - 1) * 1000) = 100000 - 4000 = 96000
      expect(team.balance, 100000.0);
      expect(team.slotsRemaining, 5);
      expect(team.maxBidAllowed, 96000.0);

      // Add 1 bought player at 20000
      final player1 = Player(
        id: 'p1',
        name: 'Player 1',
        place: 'Kochi',
        phoneNumber: '1111111111',
        category: PlayingCategory.allrounder,
        jerseySize: JerseySize.large,
        jerseyNumber: '7',
      );

      final updatedTeam = team.copyWith(
        boughtPlayers: [
          BoughtPlayerInfo(player: player1, bidAmount: 20000.0),
        ],
      );

      // Balance = 80000, slots remaining = 4
      // Max Bid = 80000 - ((4 - 1) * 1000) = 80000 - 3000 = 77000
      expect(updatedTeam.balance, 80000.0);
      expect(updatedTeam.slotsRemaining, 4);
      expect(updatedTeam.maxBidAllowed, 77000.0);
    });

    test('Deleting team releases drafted players back to available pool', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PlayerStorageService();
      await storage.loadData();

      final availableBefore = storage.getAvailableAuctionPlayers().length;
      final playerToDraft = storage.getAvailableAuctionPlayers().first;
      final team = storage.teams.first;

      // Sell player
      await storage.sellPlayerToTeam(
        teamId: team.id,
        player: playerToDraft,
        bidPrice: 5000.0,
      );

      expect(storage.isPlayerSold(playerToDraft.id), isTrue);
      expect(storage.getAvailableAuctionPlayers().length, availableBefore - 1);

      // Delete the team
      await storage.deleteAuctionTeam(team.id);

      // Player should be back in available pool
      expect(storage.isPlayerSold(playerToDraft.id), isFalse);
      expect(storage.getAvailableAuctionPlayers().length, availableBefore);
    });

    test('Unsold players can be marked and re-entered to pool', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PlayerStorageService();
      await storage.loadData();

      // Add a fresh player to ensure they are in available pool
      final testP = Player(
        id: 'unsold_test_p',
        name: 'Test Unsold',
        place: 'Kollam',
        phoneNumber: '9999999999',
        category: PlayingCategory.bowler,
        jerseySize: JerseySize.medium,
        jerseyNumber: '11',
      );
      await storage.addPlayer(testP);

      expect(storage.isPlayerUnsold(testP.id), isFalse);
      expect(storage.getAvailableAuctionPlayers().any((p) => p.id == testP.id), isTrue);

      await storage.markPlayerUnsold(testP.id);
      expect(storage.isPlayerUnsold(testP.id), isTrue);
      expect(storage.getAvailableAuctionPlayers().any((p) => p.id == testP.id), isFalse);

      await storage.reEnterPlayerToPool(testP.id);
      expect(storage.isPlayerUnsold(testP.id), isFalse);
      expect(storage.getAvailableAuctionPlayers().any((p) => p.id == testP.id), isTrue);
    });

    test('Auction inclusion/exclusion toggle and bulk selection', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PlayerStorageService();
      await storage.loadData();

      expect(storage.players.isNotEmpty, isTrue);
      final p1 = storage.players[0];
      final p2 = storage.players[1];

      // Initially all players are included
      expect(storage.isPlayerIncludedInAuction(p1.id), isTrue);
      expect(storage.isPlayerIncludedInAuction(p2.id), isTrue);
      expect(storage.isPlayerExcludedFromAuction(p1.id), isFalse);

      // Exclude p1
      await storage.setPlayerAuctionInclusion(p1.id, false);
      expect(storage.isPlayerIncludedInAuction(p1.id), isFalse);
      expect(storage.isPlayerExcludedFromAuction(p1.id), isTrue);
      expect(storage.getAvailableAuctionPlayers().any((p) => p.id == p1.id), isFalse);
      expect(storage.getExcludedAuctionPlayers().any((p) => p.id == p1.id), isTrue);

      // Toggle p1 back to included
      await storage.togglePlayerAuctionInclusion(p1.id);
      expect(storage.isPlayerIncludedInAuction(p1.id), isTrue);
      expect(storage.getAvailableAuctionPlayers().any((p) => p.id == p1.id), isTrue);

      // Bulk exclusion: Unselect all
      await storage.setAllPlayersAuctionInclusion(false);
      expect(storage.getAvailableAuctionPlayers().isEmpty, isTrue);
      expect(storage.totalIncludedAuctionPlayersCount, 0);

      // Bulk inclusion: Select all
      await storage.setAllPlayersAuctionInclusion(true);
      expect(storage.getAvailableAuctionPlayers().length, storage.players.length);
      expect(storage.totalIncludedAuctionPlayersCount, storage.players.length);
    });

    test('PostSpinDisplaySettings model serialization and storage persistence', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PlayerStorageService();
      await storage.loadData();

      // Default settings check
      final defaults = storage.displaySettings;
      expect(defaults.showPhoto, isTrue);
      expect(defaults.showSlNo, isTrue);
      expect(defaults.showName, isTrue);
      expect(defaults.showCategory, isTrue);
      expect(defaults.showPlace, isTrue);
      expect(defaults.showJerseyNumber, isTrue);
      expect(defaults.showClub, isTrue);
      expect(defaults.showJerseySize, isTrue);
      expect(defaults.showPhoneNumber, isFalse);

      // Customize settings
      final customized = defaults.copyWith(
        showPhoto: false,
        showPhoneNumber: true,
        showJerseySize: false,
      );

      await storage.updateDisplaySettings(customized);
      expect(storage.displaySettings.showPhoto, isFalse);
      expect(storage.displaySettings.showPhoneNumber, isTrue);
      expect(storage.displaySettings.showJerseySize, isFalse);
      expect(storage.displaySettings.showName, isTrue);

      // Test JSON round-trip
      final jsonStr = customized.toJson();
      final fromJson = PostSpinDisplaySettings.fromJson(jsonStr);
      expect(fromJson.showPhoto, isFalse);
      expect(fromJson.showPhoneNumber, isTrue);
      expect(fromJson.showJerseySize, isFalse);
      expect(fromJson.showPlace, isTrue);
    });

    test('Admin PIN authentication, session, and changing PIN logic', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = PlayerStorageService();
      await storage.loadData();

      // Initially not logged in as admin
      expect(storage.isAdminLoggedIn, isFalse);
      expect(storage.adminPin, '1234');

      // Wrong PIN fails
      final wrongLogin = await storage.loginAdmin('9999');
      expect(wrongLogin, isFalse);
      expect(storage.isAdminLoggedIn, isFalse);

      // Correct PIN succeeds
      final correctLogin = await storage.loginAdmin('1234');
      expect(correctLogin, isTrue);
      expect(storage.isAdminLoggedIn, isTrue);

      // Change PIN with wrong current PIN fails
      final failedChange = await storage.changeAdminPin('0000', '5678');
      expect(failedChange, isFalse);
      expect(storage.adminPin, '1234');

      // Change PIN with valid current PIN succeeds
      final successfulChange = await storage.changeAdminPin('1234', '5678');
      expect(successfulChange, isTrue);
      expect(storage.adminPin, '5678');

      // Logout Admin
      await storage.logoutAdmin();
      expect(storage.isAdminLoggedIn, isFalse);

      // Old PIN no longer works
      expect(await storage.loginAdmin('1234'), isFalse);
      // New PIN works
      expect(await storage.loginAdmin('5678'), isTrue);
    });

    test('SquadBannerDisplaySettings and Team Squad PDF generation', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      const defaultSettings = SquadBannerDisplaySettings();
      expect(defaultSettings.showPhoto, isTrue);
      expect(defaultSettings.showSoldAmount, isTrue);
      expect(defaultSettings.showPlace, isTrue);
      expect(defaultSettings.showCategory, isTrue);
      expect(defaultSettings.themeStyle, 'classic_green');

      final customSettings = defaultSettings.copyWith(
        showPlace: false,
        themeStyle: 'golden_dark',
      );
      expect(customSettings.showPlace, isFalse);
      expect(customSettings.themeStyle, 'golden_dark');

      final jsonStr = customSettings.toJson();
      final roundTrip = SquadBannerDisplaySettings.fromJson(jsonStr);
      expect(roundTrip.showPlace, isFalse);
      expect(roundTrip.themeStyle, 'golden_dark');
      expect(roundTrip.showSoldAmount, isTrue);

      // Verify PDF Generation
      final team = storage.teams.first;
      final pdfBytes = PdfGeneratorService.generateTeamSquadPdf(
        tournament: storage.tournament,
        team: team,
        settings: customSettings,
      );

      expect(pdfBytes.isNotEmpty, isTrue);
      final pdfHeader = String.fromCharCodes(pdfBytes.sublist(0, 8));
      expect(pdfHeader.startsWith('%PDF-1.4'), isTrue);
    });

    test('Google Database Cloud Service configuration and payload', () {
      final service = CloudDatabaseService();
      expect(service.isConfigured, isFalse);

      final config = const CloudSyncConfig(
        databaseUrl: 'https://test-cricket-default-rtdb.firebaseio.com',
        tournamentRoomId: 'ipl_2026',
        autoSyncEnabled: true,
      );
      expect(config.isConfigured, isTrue);

      final spectatorUrl = service.getPublicSpectatorUrl(currentOrigin: 'https://cricket.app');
      expect(spectatorUrl, contains('https://cricket.app/?mode=spectator&room='));

      // Test payload serialization
      final payload = CloudAuctionPayload(
        tournament: storageTestTournament(),
        players: [],
        teams: AuctionTeam.defaultTeams(),
        unsoldPlayerIds: ['p1'],
        excludedPlayerIds: ['p2'],
      );

      final map = payload.toMap();
      final fromMap = CloudAuctionPayload.fromMap(map);
      expect(fromMap.tournament.name, payload.tournament.name);
      expect(fromMap.teams.length, payload.teams.length);
      expect(fromMap.unsoldPlayerIds, ['p1']);
      expect(fromMap.excludedPlayerIds, ['p2']);

      // Test map-based players decoding (Firebase Map dictionary format)
      final mapFormatPayload = {
        'tournament': payload.tournament.toMap(),
        'players': {
          'p1': {'id': 'p1', 'name': 'Player 1', 'category': 'batter', 'place': 'City', 'phone': '9876543210', 'jerseyNumber': 10, 'registeredAt': DateTime.now().toIso8601String()},
        },
        'teams': payload.teams.map((t) => t.toMap()).toList(),
      };
      final fromFirebaseMap = CloudAuctionPayload.fromMap(mapFormatPayload);
      expect(fromFirebaseMap.players.length, 1);
      expect(fromFirebaseMap.players.first.name, 'Player 1');
    });
  });

  group('UI Smoke & Navigation Tests', () {
    testWidgets('Public Player View: Loads only Player Registration with Admin Login button', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const CricketTournamentApp(startAsAdmin: false));
      await tester.pumpAndSettle();

      // Tournament header
      expect(find.text('Kerala Cricket Championship 2026'), findsWidgets);
      expect(find.text('Player Registration Portal'), findsWidgets);

      // Admin Login button is present in App Bar
      expect(find.text('Admin Login'), findsWidgets);
      expect(find.text('Live Auction & Squads'), findsWidgets);

      // Auction Wheel and Squad Roster navigation tabs are hidden from public players
      expect(find.text('Squad Roster'), findsNothing);
      expect(find.text('Auction Wheel'), findsNothing);

      // Player registration form elements are visible
      expect(find.text('Player Full Name *'), findsWidgets);
      expect(find.text('Player Place / City *'), findsWidgets);
      expect(find.text('COMPLETE REGISTRATION'), findsWidgets);
    });

    testWidgets('Admin View: Loads full suite with Roster, Auction Wheel, and Team Squads tabs', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const CricketTournamentApp(startAsAdmin: true));
      await tester.pumpAndSettle();

      expect(find.text('Kerala Cricket Championship 2026'), findsWidgets);
      expect(find.text('ADMIN'), findsWidgets);
      expect(find.text('Registration'), findsWidgets);
      expect(find.text('Squad Roster'), findsWidgets);
      expect(find.text('Auction Wheel'), findsWidgets);
      expect(find.text('Team Squads'), findsWidgets);

      // Navigate to Squad Roster
      await tester.tap(find.text('Squad Roster'));
      await tester.pumpAndSettle();

      expect(find.text('Squad Roster'), findsWidgets);
      expect(find.byIcon(Icons.share_outlined), findsWidgets);
      expect(find.byIcon(Icons.analytics_outlined), findsWidgets);

      // Navigate to Auction Wheel
      await tester.tap(find.text('Auction Wheel'));
      await tester.pumpAndSettle();

      expect(find.text('Cricket Auction Spinning Wheel'), findsWidgets);
      expect(find.text('MANUAL'), findsWidgets);

      // Navigate to Team Squads
      await tester.tap(find.text('Team Squads'));
      await tester.pumpAndSettle();

      expect(find.text('Team Squads & Banners'), findsWidgets);
      expect(find.text('Download Banner Image'), findsWidgets);
      expect(find.text('Download Squad PDF'), findsWidgets);
      expect(find.text('WhatsApp Roster'), findsWidgets);
    });

    testWidgets('Spectator Mode: Loads non-editable stream with Team Squads as home', (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const CricketTournamentApp(startAsSpectator: true));
      await tester.pumpAndSettle();

      // Spectator banner and read-only title
      expect(find.text('Live Spectator Stream • Read-Only'), findsWidgets);
      expect(find.text('SPECTATOR LIVE VIEW • OFFICIAL READ-ONLY SQUAD FEED'), findsWidgets);

      // Admin button is absent
      expect(find.text('Admin Login'), findsNothing);
      expect(find.text('ADMIN'), findsNothing);

      // Team Squads banner tools are available to viewers
      expect(find.text('Download Banner Image'), findsWidgets);
      expect(find.text('Download Squad PDF'), findsWidgets);
      expect(find.text('WhatsApp Roster'), findsWidgets);

      // Can navigate to Live Auction in read-only mode
      await tester.tap(find.text('Live Auction'));
      await tester.pumpAndSettle();

      expect(find.text('LIVE SPECTATOR VIEW • NON-EDITABLE AUCTION STREAM'), findsWidgets);

      // Spectator Auction Wheel restrictions:
      // Spin and Manual buttons are absent, replaced by stats buttons
      expect(find.text('TEAM PURSES & STATS'), findsOneWidget);
      expect(find.text('SQUAD LISTS'), findsOneWidget);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('SPIN!'), findsNothing);
      expect(find.text('MANUAL'), findsNothing);

      // Tap Team Purses & Stats to view statistics
      await tester.tap(find.text('TEAM PURSES & STATS'));
      await tester.pumpAndSettle();

      expect(find.text('Team Purses & Squad Statistics'), findsOneWidget);
      expect(find.text('Live Budgets, Balances, Max Bids & Squad Details'), findsOneWidget);
      expect(find.text('Add Team'), findsNothing);
    });

    test('Multi-tournament management: create, switch, data isolation, and URLs', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      // Default tournament exists
      expect(storage.allTournaments.isNotEmpty, isTrue);
      final defaultT = storage.tournament;

      // Add a player to default tournament
      final p1 = Player(
        id: 'p_default_1',
        name: 'Default Player 1',
        place: 'Kozhikode',
        phoneNumber: '9998887771',
        category: PlayingCategory.batter,
        jerseySize: JerseySize.large,
        jerseyNumber: '10',
      );
      await storage.addPlayer(p1);
      expect(storage.players.any((p) => p.id == 'p_default_1'), isTrue);

      // Create a brand new tournament
      final newTournament = await storage.createTournament(
        name: 'Kerala Premier League',
        venue: 'Kochi Stadium',
        startDate: DateTime(2026, 3, 1),
        endDate: DateTime(2026, 3, 10),
        registrationFee: 250.0,
        organizer: 'Kerala Cricket Board',
      );
      expect(storage.allTournaments.any((t) => t.id == newTournament.id), isTrue);

      // Switch to new tournament
      await storage.switchTournament(newTournament.id);
      expect(storage.activeTournamentId, newTournament.id);
      expect(storage.tournament.name, 'Kerala Premier League');

      // Verify data isolation: new tournament does not have default tournament player
      expect(storage.players.any((p) => p.id == 'p_default_1'), isFalse);

      // Add a player to new tournament
      final p2 = Player(
        id: 'p_kpl_1',
        name: 'KPL Star',
        place: 'Kochi',
        phoneNumber: '9998887772',
        category: PlayingCategory.allrounder,
        jerseySize: JerseySize.medium,
        jerseyNumber: '07',
      );
      await storage.addPlayer(p2);
      expect(storage.players.any((p) => p.id == 'p_kpl_1'), isTrue);

      // Switch back to default tournament
      await storage.switchTournament(defaultT.id);
      expect(storage.activeTournamentId, defaultT.id);
      expect(storage.players.any((p) => p.id == 'p_default_1'), isTrue);
      expect(storage.players.any((p) => p.id == 'p_kpl_1'), isFalse);

      // Verify URL generators include isolated cloud rooms when cloud is configured
      await storage.cloudService.saveConfig(
        storage.cloudService.config.copyWith(
          databaseUrl: 'https://test-db.firebaseio.com',
          tournamentRoomId: 'cric_live',
        ),
      );

      final regUrl = storage.getShareableRegistrationUrl(newTournament.id);
      expect(regUrl, contains('tournament=${newTournament.id}'));
      expect(regUrl, contains('room=cric_live_${newTournament.id}'));

      final specUrl = storage.getShareableSpectatorUrl(newTournament.id);
      expect(specUrl, contains('tournament=${newTournament.id}'));
      expect(specUrl, contains('mode=spectator'));
      expect(specUrl, contains('room=cric_live_${newTournament.id}'));

      // Verify that initial tournament from URL parameter initializes storage on a fresh device
      final freshStorage = PlayerStorageService(initialTournamentIdFromUrl: 't_shared_remote_88');
      await freshStorage.loadData();
      expect(freshStorage.activeTournamentId, 't_shared_remote_88');
      expect(freshStorage.allTournaments.any((t) => t.id == 't_shared_remote_88'), isTrue);

      // Delete new tournament
      final deleted = await storage.deleteTournament(newTournament.id);
      expect(deleted, isTrue);
      expect(storage.allTournaments.any((t) => t.id == newTournament.id), isFalse);
    });

    test('Direct draft adds player to squad with optional role and fee', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      final team = storage.teams.first;
      final testPlayer = Player(
        id: 'draft_test_1',
        name: 'Direct Drafted Star',
        place: 'Kochi',
        phoneNumber: '9847000001',
        category: PlayingCategory.allrounder,
        jerseySize: JerseySize.large,
        jerseyNumber: '10',
      );
      await storage.addPlayer(testPlayer);

      expect(storage.isPlayerBought(testPlayer.id), isFalse);

      // Direct draft as Icon player
      final success = await storage.directDraftPlayer(
        teamId: team.id,
        player: testPlayer,
        draftAmount: 15000.0,
        squadRole: 'icon',
      );
      expect(success, isTrue);
      expect(storage.isPlayerBought(testPlayer.id), isTrue);

      final updatedTeam = storage.teams.firstWhere((t) => t.id == team.id);
      final draftedPlayer = updatedTeam.boughtPlayers.firstWhere((b) => b.player.id == testPlayer.id);
      expect(draftedPlayer.isDirectDraft, isTrue);
      expect(draftedPlayer.isIconPlayer, isTrue);
      expect(draftedPlayer.roleShortCode, 'ICON');
      expect(draftedPlayer.bidAmount, 15000.0);

      // Assign as Captain
      await storage.setPlayerSquadRole(team.id, testPlayer.id, 'captain');
      final teamAfterCaptain = storage.teams.firstWhere((t) => t.id == team.id);
      final captainPlayer = teamAfterCaptain.boughtPlayers.firstWhere((b) => b.player.id == testPlayer.id);
      expect(captainPlayer.isCaptain, isTrue);
      expect(captainPlayer.roleShortCode, 'C');

      // Release player from squad
      await storage.releasePlayerFromTeam(team.id, testPlayer.id);
      expect(storage.isPlayerBought(testPlayer.id), isFalse);
    });

    test('Unique Captain and Vice-Captain role enforcement in team squad', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      final team = storage.teams.first;
      final p1 = Player(
        id: 'cap_1',
        name: 'Captain One',
        place: 'Calicut',
        phoneNumber: '9847000002',
        category: PlayingCategory.batter,
        jerseySize: JerseySize.medium,
        jerseyNumber: '18',
      );
      final p2 = Player(
        id: 'cap_2',
        name: 'Captain Two',
        place: 'Malappuram',
        phoneNumber: '9847000003',
        category: PlayingCategory.bowler,
        jerseySize: JerseySize.large,
        jerseyNumber: '99',
      );
      await storage.addPlayer(p1);
      await storage.addPlayer(p2);

      await storage.directDraftPlayer(teamId: team.id, player: p1, draftAmount: 5000, squadRole: 'captain');
      await storage.directDraftPlayer(teamId: team.id, player: p2, draftAmount: 5000, squadRole: 'captain');

      final currentTeam = storage.teams.firstWhere((t) => t.id == team.id);
      final c1 = currentTeam.boughtPlayers.firstWhere((b) => b.player.id == p1.id);
      final c2 = currentTeam.boughtPlayers.firstWhere((b) => b.player.id == p2.id);

      // p2 became captain, p1's captain role was automatically cleared
      expect(c2.isCaptain, isTrue);
      expect(c1.isCaptain, isFalse);
      expect(c1.squadRole, isNull);
    });

    test('Tournament Sponsors & Title Sponsor serialization and integrity', () {
      final sponsors = [
        TournamentSponsor(id: 'sp_1', name: 'Pepsi', category: 'Beverage Partner'),
        TournamentSponsor(id: 'sp_2', name: 'SS Cricket', category: 'Kit Sponsor'),
      ];

      final tournament = TournamentInfo(
        name: 'Super Trophy 2026',
        venue: 'Eden Gardens',
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 10),
        titleSponsor: 'Dream11',
        sponsors: sponsors,
        registrationFee: 500.0,
      );

      final map = tournament.toMap();
      expect(map['titleSponsor'], 'Dream11');
      expect((map['sponsors'] as List).length, 2);

      final restored = TournamentInfo.fromMap(map);
      expect(restored.titleSponsor, 'Dream11');
      expect(restored.sponsors.length, 2);
      expect(restored.sponsors.first.name, 'Pepsi');
      expect(restored.sponsors.first.category, 'Beverage Partner');
    });

    test('WhatsApp registration message formatting', () {
      final player = Player(
        id: 'wa_p1',
        name: 'Rohit Sharma',
        place: 'Nagpur',
        phoneNumber: '9876543210',
        category: PlayingCategory.batter,
        jerseySize: JerseySize.xl,
        jerseyNumber: '45',
      );

      final tournament = TournamentInfo(
        name: 'India Champions Cup',
        venue: 'Wankhede Stadium',
        startDate: DateTime(2026, 5, 1),
        endDate: DateTime(2026, 5, 15),
        registrationFee: 1000.0,
      );

      final message = ContactLauncherService.formatRegistrationWhatsAppMessage(
        player: player,
        slNo: 45,
        tournament: tournament,
      );

      expect(message, contains('INDIA CHAMPIONS CUP'));
      expect(message, contains('Rohit Sharma'));
      expect(message, contains('#45'));
      expect(message, contains('Batter'));
      expect(message, contains('Wankhede Stadium'));
      expect(message, contains('₹1000'));
    });

    test('Team Management model and storage handles owner, icon, and shortCode', () async {
      final storage = PlayerStorageService();
      await storage.loadData();

      await storage.addAuctionTeam(
        name: 'Unique Test Franchise',
        totalPurse: 150000,
        requiredPlayers: 15,
        minBasePrice: 2000,
        ownerName: 'Mukesh K',
        iconPlayer: 'S Sreesanth',
        shortCode: 'UTF',
        colorHex: '#FF9933',
      );

      final added = storage.teams.firstWhere((t) => t.name == 'Unique Test Franchise');
      expect(added.ownerName, 'Mukesh K');
      expect(added.iconPlayer, 'S Sreesanth');
      expect(added.shortCode, 'UTF');
      expect(added.colorHex, '#FF9933');

      // Update team details
      await storage.updateTeamPurseSettings(
        teamId: added.id,
        name: 'Unique Test Franchise Kerala',
        totalPurse: 180000,
        requiredPlayers: 16,
        minBasePrice: 2500,
        ownerName: 'Kerala Cricket Group',
        iconPlayer: 'Sanju Samson',
        shortCode: 'UTF-K',
        colorHex: '#008080',
      );

      final updated = storage.teams.firstWhere((t) => t.id == added.id);
      expect(updated.name, 'Unique Test Franchise Kerala');
      expect(updated.ownerName, 'Kerala Cricket Group');
      expect(updated.iconPlayer, 'Sanju Samson');
      expect(updated.shortCode, 'UTF-K');
      expect(updated.colorHex, '#008080');
      expect(updated.totalPurse, 180000);
    });
  });
}

TournamentInfo storageTestTournament() {
  return TournamentInfo(
    name: 'Test Cup',
    venue: 'Test Ground',
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 1, 5),
  );
}
