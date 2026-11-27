abstract class DownloadHelper {
  static void saveFile({
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) {
    throw UnsupportedError('Cannot download file without platform implementation');
  }
}

