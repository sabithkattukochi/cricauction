import 'url_opener_stub.dart'
    if (dart.library.js_interop) 'url_opener_web.dart';

void openUrl(String url, {String target = '_blank'}) {
  openBrowserUrl(url, target: target);
}
