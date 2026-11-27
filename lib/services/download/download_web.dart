import 'dart:convert';
import 'package:web/web.dart' as web;

class DownloadHelperImpl {
  static void saveFile({
    required List<int> bytes,
    required String filename,
    required String mimeType,
  }) {
    final base64Data = base64Encode(bytes);
    final url = 'data:$mimeType;base64,$base64Data';
    final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
    anchor.href = url;
    anchor.download = filename;
    web.document.body?.appendChild(anchor);
    anchor.click();
    anchor.remove();
  }
}

