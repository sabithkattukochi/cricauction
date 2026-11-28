import 'dart:convert';
import '../models/player_model.dart';
import '../models/squad_banner_settings.dart';
import '../models/team_auction_model.dart';
import '../models/tournament_model.dart';

class PdfGeneratorService {
  /// Generates a valid PDF 1.4 document containing the official team squad sheet.
  static List<int> generateTeamSquadPdf({
    required TournamentInfo tournament,
    required AuctionTeam team,
    SquadBannerDisplaySettings settings = const SquadBannerDisplaySettings(),
  }) {
    final pdf = _PdfDocument();
    final players = team.boughtPlayers;

    const int playersPerPage = 14;
    final int totalPages = (players.isEmpty ? 1 : ((players.length - 1) ~/ playersPerPage) + 1);

    for (int pageIndex = 0; pageIndex < totalPages; pageIndex++) {
      final startIndex = pageIndex * playersPerPage;
      final endIndex = (startIndex + playersPerPage < players.length) ? startIndex + playersPerPage : players.length;
      final pagePlayers = players.sublist(startIndex, endIndex);

      final content = StringBuffer();
      const double pageWidth = 595.0;

      // 1. Top Green Header Bar (Tournament)
      content.writeln('0.058 0.353 0.22 rg'); // #0F5A38
      content.writeln('0 766 $pageWidth 76 re f');

      // Top Gold Accent Line
      content.writeln('1.0 0.843 0.0 rg'); // Gold
      content.writeln('0 762 $pageWidth 4 re f');

      // Header Text: Tournament Name & Title Sponsor
      if (tournament.titleSponsor != null && tournament.titleSponsor!.isNotEmpty) {
        content.writeln('BT /F1 8.5 Tf 1 0.85 0.2 rg 24 818 Td');
        content.writeln('(${_escapePdf('${tournament.titleSponsor!.toUpperCase()} PRESENTS')}) Tj ET');
        content.writeln('BT /F1 15 Tf 1 1 1 rg 24 802 Td');
        content.writeln('(${_escapePdf(tournament.name.toUpperCase())}) Tj ET');
      } else {
        content.writeln('BT /F1 16 Tf 1 1 1 rg 24 804 Td');
        content.writeln('(${_escapePdf(tournament.name.toUpperCase())}) Tj ET');
      }

      // Header Subtitle: Venue & Dates
      final dateStr = '${_formatDate(tournament.startDate)} - ${_formatDate(tournament.endDate)}';
      content.writeln('BT /F2 9.5 Tf 0.85 0.95 0.88 rg 24 788 Td');
      content.writeln('(${_escapePdf('OFFICIAL AUCTION SQUAD • Venue: ${tournament.venue}   |   Dates: $dateStr')}) Tj ET');

      // 2. Team Banner Box
      const double teamBoxY = 690.0;
      content.writeln('0.94 0.96 0.95 rg 20 $teamBoxY 555 64 re f');
      content.writeln('0.058 0.353 0.22 RG 1.5 w 20 $teamBoxY 555 64 re S');

      // Gold vertical decorative indicator
      content.writeln('0.83 0.55 0.0 rg 20 $teamBoxY 6 64 re f');

      // Team Name
      content.writeln('BT /F1 15 Tf 0.058 0.353 0.22 rg 36 ${teamBoxY + 40} Td');
      content.writeln('(${_escapePdf(team.name.toUpperCase())}) Tj ET');

      // Team Budget & Stats Pill
      final spentStr = '₹${team.totalSpent.toInt()}';
      final balanceStr = '₹${team.balance.toInt()}';
      final purseStr = '₹${team.totalPurse.toInt()}';
      final statsText = 'Purse: $purseStr   |   Spent: $spentStr   |   Balance: $balanceStr   |   Squad: ${team.boughtPlayers.length}/${team.requiredPlayers} Players';
      content.writeln('BT /F2 9.5 Tf 0.2 0.3 0.2 rg 36 ${teamBoxY + 22} Td');
      content.writeln('(${_escapePdf(statsText)}) Tj ET');

      // 3. Table Column Positions & Headers
      const double tableTop = 660.0;
      const double rowHeight = 24.0;
      const double colXSl = 24.0;
      const double colXName = 60.0;
      const double colXRole = 200.0;
      const double colXPrice = 280.0;
      const double colXPlace = 370.0;
      const double colXJersey = 460.0;
      const double colXClub = 505.0;

      // Table Header Row Background
      content.writeln('0.88 0.92 0.89 rg 20 ${tableTop - 6} 555 24 re f');
      content.writeln('0.5 0.65 0.55 RG 0.8 w 20 ${tableTop - 6} 555 24 re S');

      // Table Header Labels
      content.writeln('BT /F1 9 Tf 0.05 0.25 0.15 rg');
      content.writeln('$colXSl $tableTop Td (SL) Tj');
      content.writeln('${colXName - colXSl} 0 Td (PLAYER NAME) Tj');
      content.writeln('${colXRole - colXName} 0 Td (CATEGORY / ROLE) Tj');
      content.writeln('${colXPrice - colXRole} 0 Td (SOLD PRICE) Tj');
      content.writeln('${colXPlace - colXPrice} 0 Td (HOMETOWN) Tj');
      content.writeln('${colXJersey - colXPlace} 0 Td (KIT #) Tj');
      content.writeln('${colXClub - colXJersey} 0 Td (CLUB) Tj');
      content.writeln('ET');

      // 4. Table Rows
      double currentY = tableTop - rowHeight - 6;

      for (int i = 0; i < pagePlayers.length; i++) {
        final b = pagePlayers[i];
        final p = b.player;
        final slNo = startIndex + i + 1;
        final isEven = i % 2 == 0;

        if (isEven) {
          content.writeln('0.98 0.98 0.98 rg 20 $currentY 555 24 re f');
        }

        content.writeln('0.86 0.88 0.87 RG 0.5 w 20 $currentY m 575 $currentY l S');
        final rowTextY = currentY + 7;

        // Sl
        content.writeln('BT /F1 9 Tf 0.05 0.35 0.2 rg $colXSl $rowTextY Td (#${slNo.toString().padLeft(2, '0')}) Tj ET');

        // Player Name
        content.writeln('BT /F1 9.5 Tf 0.1 0.1 0.1 rg $colXName $rowTextY Td (${_escapePdf(_truncate(p.name, 22))}) Tj ET');

        // Role & Squad Role (C, VC, ICON)
        String roleStr = settings.showCategory ? p.category.label : '';
        if (b.isCaptain) {
          roleStr = roleStr.isNotEmpty ? '$roleStr (C)' : 'Captain (C)';
        } else if (b.isViceCaptain) {
          roleStr = roleStr.isNotEmpty ? '$roleStr (VC)' : 'Vice-Capt (VC)';
        } else if (b.isIconPlayer) {
          roleStr = roleStr.isNotEmpty ? '$roleStr (ICON)' : 'Icon Player';
        }
        if (roleStr.isEmpty) roleStr = '-';
        content.writeln('BT /F2 8.5 Tf 0.2 0.3 0.2 rg $colXRole $rowTextY Td (${_escapePdf(roleStr)}) Tj ET');

        // Sold Price / Direct Draft
        String priceStr = settings.showSoldAmount ? '₹${b.bidAmount.toInt()}' : '-';
        if (b.isDirectDraft) {
          priceStr = b.bidAmount > 0 ? '₹${b.bidAmount.toInt()} (Draft)' : 'Direct Draft';
        }
        content.writeln('BT /F1 9 Tf 0.8 0.45 0.0 rg $colXPrice $rowTextY Td (${_escapePdf(priceStr)}) Tj ET');

        // Hometown
        final placeStr = settings.showPlace ? _truncate(p.place, 14) : '-';
        content.writeln('BT /F2 8.5 Tf 0.3 0.3 0.3 rg $colXPlace $rowTextY Td (${_escapePdf(placeStr)}) Tj ET');

        // Jersey #
        final jerseyStr = settings.showJerseyNumber ? '#${p.jerseyNumber}' : '-';
        content.writeln('BT /F2 8.5 Tf 0.2 0.4 0.2 rg $colXJersey $rowTextY Td (${_escapePdf(jerseyStr)}) Tj ET');

        // Club
        final clubStr = settings.showClub && (p.club != null && p.club!.isNotEmpty) ? _truncate(p.club!, 12) : '-';
        content.writeln('BT /F2 8 Tf 0.4 0.4 0.4 rg $colXClub $rowTextY Td (${_escapePdf(clubStr)}) Tj ET');

        currentY -= rowHeight;
      }

      // If no players bought yet
      if (pagePlayers.isEmpty) {
        content.writeln('BT /F2 11 Tf 0.5 0.5 0.5 rg 180 560 Td (No players recruited into this squad yet.) Tj ET');
      }

      // 5. Summary Box on Last Page
      if (pageIndex == totalPages - 1 && players.isNotEmpty) {
        const double summaryBoxY = 120.0;
        content.writeln('0.95 0.97 0.96 rg 20 $summaryBoxY 555 80 re f');
        content.writeln('0.058 0.353 0.22 RG 1 w 20 $summaryBoxY 555 80 re S');

        content.writeln('BT /F1 10 Tf 0.058 0.353 0.22 rg 32 ${summaryBoxY + 60} Td (SQUAD COMPOSITION & FINANCIAL SUMMARY) Tj ET');

        // Category breakdown
        final Map<PlayingCategory, int> catCounts = {};
        for (var b in players) {
          catCounts[b.player.category] = (catCounts[b.player.category] ?? 0) + 1;
        }

        final bufferRoles = StringBuffer('Squad Composition: ');
        for (var c in PlayingCategory.values) {
          bufferRoles.write('${c.label}: ${catCounts[c] ?? 0}   ');
        }
        content.writeln('BT /F2 8.5 Tf 0.2 0.2 0.2 rg 32 ${summaryBoxY + 40} Td (${_escapePdf(bufferRoles.toString())}) Tj ET');

        // Financial metrics
        final avgCost = players.isNotEmpty ? (team.totalSpent / players.length).round() : 0;
        final highestBid = players.fold<double>(0.0, (max, b) => b.bidAmount > max ? b.bidAmount : max);
        final finStr = 'Total Spent: $spentStr   |   Avg Cost/Player: ₹$avgCost   |   Highest Bid: ₹${highestBid.toInt()}   |   Remaining Purse: $balanceStr';
        content.writeln('BT /F2 8.5 Tf 0.1 0.4 0.2 rg 32 ${summaryBoxY + 20} Td (${_escapePdf(finStr)}) Tj ET');
      }

      // 6. Footer (Page numbers & Sponsors)
      content.writeln('0.8 0.8 0.8 RG 0.5 w 20 40 555 0.5 re S');
      final sponsorPrefix = (tournament.titleSponsor != null && tournament.titleSponsor!.isNotEmpty)
          ? 'Title Sponsor: ${tournament.titleSponsor}  |  '
          : '';
      content.writeln('BT /F2 8 Tf 0.5 0.5 0.5 rg 24 26 Td (${_escapePdf('$sponsorPrefix${tournament.name} Official Squad Accreditation')} - Generated on ${_formatDate(DateTime.now())}) Tj ET');
      content.writeln('BT /F2 8 Tf 0.5 0.5 0.5 rg 480 26 Td (Page ${pageIndex + 1} of $totalPages) Tj ET');

      pdf.addPage(content.toString());
    }

    return pdf.build();
  }

  /// Generates a valid PDF 1.4 document containing the official tournament roster.
  static List<int> generateRosterPdf({
    required TournamentInfo tournament,
    required List<Player> players,
    required Map<JerseySize, int> jerseyCounts,
    required Map<PlayingCategory, int> categoryCounts,
  }) {
    final pdf = _PdfDocument();

    // Sort players chronologically by registration time for Sl No.
    final sorted = List<Player>.from(players);
    sorted.sort((a, b) => a.registeredAt.compareTo(b.registeredAt));

    const int playersPerPage = 16;
    final int totalPages = (sorted.isEmpty ? 1 : ((sorted.length - 1) ~/ playersPerPage) + 1);

    for (int pageIndex = 0; pageIndex < totalPages; pageIndex++) {
      final startIndex = pageIndex * playersPerPage;
      final endIndex = (startIndex + playersPerPage < sorted.length) ? startIndex + playersPerPage : sorted.length;
      final pagePlayers = sorted.sublist(startIndex, endIndex);

      final content = StringBuffer();

      // Page dimensions: 595 x 842 (A4 Portrait)
      const double pageWidth = 595.0;

      // 1. Top Green Header Bar
      content.writeln('0.058 0.353 0.22 rg'); // Color #0F5A38
      content.writeln('0 760 $pageWidth 82 re f');

      // Top Gold Accent Line
      content.writeln('1.0 0.843 0.0 rg'); // Gold
      content.writeln('0 756 $pageWidth 4 re f');

      // Header Text: Tournament Name
      content.writeln('BT');
      content.writeln('/F1 18 Tf'); // Helvetica-Bold 18
      content.writeln('1 1 1 rg'); // White text
      content.writeln('24 802 Td');
      content.writeln('(${_escapePdf(tournament.name.toUpperCase())}) Tj');
      content.writeln('ET');

      // Header Text: Subtitle
      content.writeln('BT');
      content.writeln('/F2 10 Tf');
      content.writeln('1 1 1 rg');
      content.writeln('24 786 Td');
      content.writeln('(OFFICIAL SQUAD ROSTER & TOURNAMENT ACCREDITATION) Tj');
      content.writeln('ET');

      // Header Text: Venue & Dates
      final dateStr = '${_formatDate(tournament.startDate)} - ${_formatDate(tournament.endDate)}';
      content.writeln('BT');
      content.writeln('/F2 9 Tf');
      content.writeln('0.85 0.95 0.88 rg');
      content.writeln('24 772 Td');
      content.writeln('(${_escapePdf('Venue: ${tournament.venue}   |   Dates: $dateStr')}) Tj');
      content.writeln('ET');

      // 2. Table Column Positions & Headers
      const double tableTop = 724.0;
      const double rowHeight = 22.0;
      const double colXSl = 24.0;
      const double colXName = 62.0;
      const double colXRole = 194.0;
      const double colXJersey = 268.0;
      const double colXSize = 318.0;
      const double colXPlace = 368.0;
      const double colXPhone = 460.0;

      // Table Header Row Background
      content.writeln('0.92 0.95 0.93 rg'); // light greenish grey
      content.writeln('20 ${tableTop - 6} 555 22 re f');
      content.writeln('0.6 0.7 0.65 RG 0.8 w');
      content.writeln('20 ${tableTop - 6} 555 22 re S');

      // Table Header Labels
      content.writeln('BT /F1 9 Tf 0.1 0.25 0.15 rg');
      content.writeln('$colXSl $tableTop Td (SL NO) Tj');
      content.writeln('${colXName - colXSl} 0 Td (PLAYER NAME) Tj');
      content.writeln('${colXRole - colXName} 0 Td (ROLE) Tj');
      content.writeln('${colXJersey - colXRole} 0 Td (J#) Tj');
      content.writeln('${colXSize - colXJersey} 0 Td (SIZE) Tj');
      content.writeln('${colXPlace - colXSize} 0 Td (HOMETOWN) Tj');
      content.writeln('${colXPhone - colXPlace} 0 Td (PHONE) Tj');
      content.writeln('ET');

      // 3. Table Rows
      double currentY = tableTop - rowHeight - 6;

      for (int i = 0; i < pagePlayers.length; i++) {
        final p = pagePlayers[i];
        final slNo = startIndex + i + 1;
        final isEven = i % 2 == 0;

        // Alternating row background
        if (isEven) {
          content.writeln('0.98 0.98 0.98 rg');
          content.writeln('20 $currentY 555 22 re f');
        }

        // Bottom row divider line
        content.writeln('0.85 0.87 0.86 RG 0.5 w');
        content.writeln('20 $currentY m 575 $currentY l S');

        final rowTextY = currentY + 6;

        // Sl No
        content.writeln('BT /F1 9 Tf 0.05 0.35 0.2 rg');
        content.writeln('$colXSl $rowTextY Td (#${slNo.toString().padLeft(2, '0')}) Tj');
        content.writeln('ET');

        // Player Name
        content.writeln('BT /F1 9 Tf 0.1 0.1 0.1 rg');
        content.writeln('$colXName $rowTextY Td (${_escapePdf(_truncate(p.name, 22))}) Tj');
        content.writeln('ET');

        // Role
        content.writeln('BT /F2 8.5 Tf 0.2 0.3 0.2 rg');
        content.writeln('$colXRole $rowTextY Td (${_escapePdf(p.category.label)}) Tj');
        content.writeln('ET');

        // Jersey Number
        content.writeln('BT /F1 9 Tf 0.7 0.3 0.0 rg');
        content.writeln('$colXJersey $rowTextY Td (#${_escapePdf(p.jerseyNumber)}) Tj');
        content.writeln('ET');

        // Jersey Size
        content.writeln('BT /F2 8.5 Tf 0.2 0.2 0.2 rg');
        content.writeln('$colXSize $rowTextY Td (${_escapePdf(p.jerseySize.shortCode)}) Tj');
        content.writeln('ET');

        // Hometown Place
        content.writeln('BT /F2 8.5 Tf 0.3 0.3 0.3 rg');
        content.writeln('$colXPlace $rowTextY Td (${_escapePdf(_truncate(p.place, 16))}) Tj');
        content.writeln('ET');

        // Phone Number
        content.writeln('BT /F2 8.5 Tf 0.1 0.4 0.2 rg');
        content.writeln('$colXPhone $rowTextY Td (${_escapePdf(p.phoneNumber)}) Tj');
        content.writeln('ET');

        currentY -= rowHeight;
      }

      // 4. Bottom Summary Box (on last page)
      if (pageIndex == totalPages - 1) {
        const double summaryBoxY = 140.0;

        // Summary Background Box
        content.writeln('0.95 0.97 0.96 rg 20 $summaryBoxY 555 70 re f');
        content.writeln('0.058 0.353 0.22 RG 1 w 20 $summaryBoxY 555 70 re S');

        // Title
        content.writeln('BT /F1 10 Tf 0.058 0.353 0.22 rg 32 ${summaryBoxY + 50} Td (TOURNAMENT KIT & ROSTER SUMMARY) Tj ET');

        // Kit Breakdown String
        final bufferSizes = StringBuffer('Jersey Sizes: ');
        for (var s in JerseySize.values) {
          bufferSizes.write('${s.shortCode}: ${jerseyCounts[s] ?? 0}   ');
        }

        content.writeln('BT /F2 8.5 Tf 0.2 0.2 0.2 rg 32 ${summaryBoxY + 32} Td (${_escapePdf(bufferSizes.toString())}) Tj ET');

        // Role Breakdown String
        final bufferRoles = StringBuffer('Squad Composition: ');
        for (var c in PlayingCategory.values) {
          bufferRoles.write('${c.label}: ${categoryCounts[c] ?? 0}   ');
        }
        bufferRoles.write('  Total: ${players.length}');

        content.writeln('BT /F2 8.5 Tf 0.2 0.2 0.2 rg 32 ${summaryBoxY + 16} Td (${_escapePdf(bufferRoles.toString())}) Tj ET');
      }

      // 5. Footer (Page numbers & Branding)
      content.writeln('0.8 0.8 0.8 RG 0.5 w 20 40 555 0.5 re S');
      content.writeln('BT /F2 8 Tf 0.5 0.5 0.5 rg 24 26 Td (Generated by Cricket Tournament Registration & Kit Portal) Tj ET');
      content.writeln('BT /F2 8 Tf 0.5 0.5 0.5 rg 480 26 Td (Page ${pageIndex + 1} of $totalPages) Tj ET');

      pdf.addPage(content.toString());
    }

    return pdf.build();
  }

  static String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  static String _escapePdf(String text) {
    return text.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static String _truncate(String text, int maxLen) {
    if (text.length <= maxLen) return text;
    return '${text.substring(0, maxLen - 2)}..';
  }
}

class _PdfDocument {
  final List<String> _pageContents = [];

  void addPage(String contentStream) {
    _pageContents.add(contentStream);
  }

  List<int> build() {
    final buffer = StringBuffer();
    buffer.writeln('%PDF-1.4');

    final List<int> offsets = [];

    void writeObj(int id, String body) {
      offsets.add(buffer.length);
      buffer.writeln('$id 0 obj');
      buffer.writeln(body);
      buffer.writeln('endobj');
    }

    int nextId = 1;

    // 1. Catalog
    final catalogId = nextId++;
    final pagesId = nextId++;

    // Fonts: F1 (Helvetica-Bold), F2 (Helvetica)
    final f1Id = nextId++;
    final f2Id = nextId++;

    final List<int> pageIds = [];
    final List<int> streamIds = [];

    for (int i = 0; i < _pageContents.length; i++) {
      pageIds.add(nextId++);
      streamIds.add(nextId++);
    }

    writeObj(catalogId, '<< /Type /Catalog /Pages $pagesId 0 R >>');
    writeObj(pagesId, '<< /Type /Pages /Kids [${pageIds.map((id) => '$id 0 R').join(' ')}] /Count ${pageIds.length} >>');
    writeObj(f1Id, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>');
    writeObj(f2Id, '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>');

    for (int i = 0; i < pageIds.length; i++) {
      final pId = pageIds[i];
      final sId = streamIds[i];
      final pageContent = _pageContents[i];

      writeObj(
        pId,
        '<< /Type /Page /Parent $pagesId 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 $f1Id 0 R /F2 $f2Id 0 R >> >> /Contents $sId 0 R >>',
      );

      final streamBytes = utf8.encode(pageContent);
      writeObj(
        sId,
        '<< /Length ${streamBytes.length} >>\nstream\n$pageContent\nendstream',
      );
    }

    // xref table
    final startXref = buffer.length;
    buffer.writeln('xref');
    buffer.writeln('0 $nextId');
    buffer.writeln('0000000000 65535 f ');
    for (var offset in offsets) {
      buffer.writeln('${offset.toString().padLeft(10, '0')} 00000 n ');
    }

    // trailer
    buffer.writeln('trailer');
    buffer.writeln('<< /Size $nextId /Root $catalogId 0 R >>');
    buffer.writeln('startxref');
    buffer.writeln('$startXref');
    buffer.writeln('%%EOF');

    return utf8.encode(buffer.toString());
  }
}
