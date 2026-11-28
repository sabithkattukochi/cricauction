import 'package:web/web.dart' as web;

void openBrowserUrl(String url, {String target = '_blank'}) {
  try {
    web.window.open(url, target);
  } catch (_) {}
}
