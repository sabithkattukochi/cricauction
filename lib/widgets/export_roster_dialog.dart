import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/player_model.dart';
import '../services/download/download_helper.dart';
import '../services/pdf_generator_service.dart';
import '../services/player_storage_service.dart';

class ExportRosterDialog extends StatefulWidget {
  final PlayerStorageService storage;

  const ExportRosterDialog({super.key, required this.storage});

  @override
  State<ExportRosterDialog> createState() => _ExportRosterDialogState();
}

class _ExportRosterDialogState extends State<ExportRosterDialog> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isDownloadingPdf = false;
  bool _isDownloadingExcel = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _generateWhatsAppSummary() {
    final t = widget.storage.tournament;
    final players = widget.storage.players;
    final jerseyCounts = widget.storage.getJerseySizeBreakdown();
    final categoryCounts = widget.storage.getCategoryBreakdown();

    final buffer = StringBuffer();
    buffer.writeln('*${t.name.toUpperCase()}*');
    buffer.writeln('*Venue:* ${t.venue}');
    buffer.writeln('*Dates:* ${_formatDate(t.startDate)} to ${_formatDate(t.endDate)}');
    if (t.organizer != null && t.organizer!.isNotEmpty) {
      buffer.writeln('*Organized by:* ${t.organizer}');
    }
    buffer.writeln('*Total Registered Players:* ${players.length}');
    buffer.writeln('');
    buffer.writeln('*SQUAD COMPOSITION:*');
    for (var cat in PlayingCategory.values) {
      buffer.writeln('• ${cat.label}: ${categoryCounts[cat] ?? 0}');
    }
    buffer.writeln('');
    buffer.writeln('*REGISTERED SQUAD ROSTER:*');

    final sorted = List<Player>.from(players);
    sorted.sort((a, b) => a.registeredAt.compareTo(b.registeredAt));

    for (int i = 0; i < sorted.length; i++) {
      final p = sorted[i];
      final slNo = i + 1;
      final clubStr = (p.club != null && p.club!.trim().isNotEmpty) ? ' (${p.club})' : '';
      buffer.writeln(
        '#$slNo. *${p.name}* | [${p.category.shortCode}] ${p.category.label} | J#${p.jerseyNumber} [Size: ${p.jerseySize.shortCode}] | ${p.place}$clubStr | ${p.phoneNumber}',
      );
    }

    buffer.writeln('');
    buffer.writeln('*JERSEY KIT PRODUCTION SUMMARY:*');
    for (var size in JerseySize.values) {
      final count = jerseyCounts[size] ?? 0;
      buffer.writeln('• ${size.label} (${size.shortCode}): $count');
    }

    return buffer.toString();
  }

  String _generateCSV() {
    final players = widget.storage.players;
    final sorted = List<Player>.from(players);
    sorted.sort((a, b) => a.registeredAt.compareTo(b.registeredAt));

    final buffer = StringBuffer();
    buffer.writeln('Sl No,Player Name,Playing Role,Jersey Number,Jersey Size,Hometown Place,Phone Number,Club or Academy,Batting Style,Bowling Style');

    for (int i = 0; i < sorted.length; i++) {
      final p = sorted[i];
      final slNo = i + 1;
      buffer.writeln(
        '$slNo,"${p.name}","${p.category.label}","${p.jerseyNumber}","${p.jerseySize.label}","${p.place}","${p.phoneNumber}","${p.club ?? ''}","${p.battingStyle ?? ''}","${p.bowlingStyle ?? ''}"',
      );
    }

    return buffer.toString();
  }

  void _downloadExcelFile() {
    setState(() => _isDownloadingExcel = true);
    try {
      final csvString = _generateCSV();
      final bytes = utf8.encode(csvString);
      final filename = '${_sanitizeFilename(widget.storage.tournament.name)}_players_roster.csv';

      DownloadHelperImpl.saveFile(
        bytes: bytes,
        filename: filename,
        mimeType: 'text/csv;charset=utf-8',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloaded Excel/CSV: $filename'),
          backgroundColor: Colors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint('Error downloading Excel: $e');
    } finally {
      setState(() => _isDownloadingExcel = false);
    }
  }

  void _downloadPdfFile() {
    setState(() => _isDownloadingPdf = true);
    try {
      final pdfBytes = PdfGeneratorService.generateRosterPdf(
        tournament: widget.storage.tournament,
        players: widget.storage.players,
        jerseyCounts: widget.storage.getJerseySizeBreakdown(),
        categoryCounts: widget.storage.getCategoryBreakdown(),
      );

      final filename = '${_sanitizeFilename(widget.storage.tournament.name)}_official_roster.pdf';

      DownloadHelperImpl.saveFile(
        bytes: pdfBytes,
        filename: filename,
        mimeType: 'application/pdf',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloaded Official PDF: $filename'),
          backgroundColor: Colors.teal,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint('Error generating PDF: $e');
    } finally {
      setState(() => _isDownloadingPdf = false);
    }
  }

  String _sanitizeFilename(String name) {
    return name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard!'),
        backgroundColor: Colors.teal,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final whatsAppText = _generateWhatsAppSummary();
    final csvText = _generateCSV();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 660),
        child: Column(
          children: [
            // Dialog Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              color: const Color(0xFF0F5A38),
              child: Row(
                children: [
                  const Icon(Icons.file_download_outlined, color: Colors.white, size: 24),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Download & Export Roster',
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'Download PDF, Excel (.csv), or Copy for WhatsApp',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Top Quick Download Actions Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: Colors.grey.shade50,
              child: Row(
                children: [
                  // Download PDF Button
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: _isDownloadingPdf
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text('Download PDF', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: _isDownloadingPdf ? null : _downloadPdfFile,
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Download Excel / CSV Button
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F5A38),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: _isDownloadingExcel
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.table_view_rounded, size: 18),
                      label: const Text('Download Excel', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      onPressed: _isDownloadingExcel ? null : _downloadExcelFile,
                    ),
                  ),
                ],
              ),
            ),

            const Divider(height: 1),

            // Tab bar (WhatsApp vs Raw Table)
            TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF0F5A38),
              indicatorColor: const Color(0xFF0F5A38),
              tabs: const [
                Tab(
                  icon: Icon(Icons.chat_outlined, size: 18),
                  text: 'WhatsApp Message Format',
                ),
                Tab(
                  icon: Icon(Icons.table_chart_outlined, size: 18),
                  text: 'Excel / CSV Raw Data',
                ),
              ],
            ),

            // Tab content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // WhatsApp Preview Tab
                  _buildPreviewTab(
                    text: whatsAppText,
                    onCopy: () => _copyToClipboard(whatsAppText, 'WhatsApp Summary'),
                    copyButtonText: 'Copy WhatsApp Message',
                    copyIcon: Icons.copy_rounded,
                  ),
                  // CSV / Excel Tab
                  _buildPreviewTab(
                    text: csvText,
                    onCopy: () => _copyToClipboard(csvText, 'CSV Table Data'),
                    copyButtonText: 'Copy CSV Text',
                    copyIcon: Icons.table_rows_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreviewTab({
    required String text,
    required VoidCallback onCopy,
    required String copyButtonText,
    required IconData copyIcon,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  text,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontFamilyFallback: ['Noto Color Emoji', 'Segoe UI Emoji', 'Apple Color Emoji'],
                    fontSize: 12,
                    height: 1.4,
                    color: Colors.black87,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF0F5A38),
              side: const BorderSide(color: Color(0xFF0F5A38), width: 1.5),
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: Icon(copyIcon, size: 18),
            label: Text(copyButtonText, style: const TextStyle(fontWeight: FontWeight.bold)),
            onPressed: onCopy,
          ),
        ],
      ),
    );
  }
}
