import 'dart:io';

class DownloadHelperImpl {
  static void saveFile({
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) {
    try {
      // In Windows / desktop, save to user Downloads or current folder
      final downloadsDir = Directory('${Platform.environment['USERPROFILE']}\\Downloads');
      final targetDir = downloadsDir.existsSync() ? downloadsDir : Directory.current;
      final file = File('${targetDir.path}\\$filename');
      file.writeAsBytesSync(bytes);
    } catch (e) {
      // fallback
      final file = File(filename);
      file.writeAsBytesSync(bytes);
    }
  }
}

