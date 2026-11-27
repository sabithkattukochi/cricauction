import 'dart:io';

void main() async {
  final port = 8080;
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print('HTTP Server listening on http://localhost:$port');

  await for (HttpRequest request in server) {
    try {
      request.response.headers.add('Access-Control-Allow-Origin', '*');
      request.response.headers.add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      request.response.headers.add('Access-Control-Allow-Headers', '*');

      if (request.method == 'OPTIONS') {
        request.response.statusCode = HttpStatus.ok;
        await request.response.close();
        continue;
      }

      var path = request.uri.path;
      if (path == '/' || path.isEmpty) {
        path = '/index.html';
      }

      var cleanPath = path.startsWith('/') ? path.substring(1) : path;
      var file = File('build/web/$cleanPath');

      if (!await file.exists()) {
        // Fallback for Flutter SPA routing or font location variance
        if (cleanPath.endsWith('.otf') || cleanPath.endsWith('.ttf')) {
          var fontName = cleanPath.split('/').last;
          var altFont1 = File('build/web/assets/fonts/$fontName');
          var altFont2 = File('build/web/fonts/$fontName');
          if (await altFont1.exists()) {
            file = altFont1;
          } else if (await altFont2.exists()) {
            file = altFont2;
          }
        }
      }

      if (await file.exists()) {
        final ext = file.path.split('.').last.toLowerCase();
        switch (ext) {
          case 'html':
            request.response.headers.contentType = ContentType.html;
            break;
          case 'js':
            request.response.headers.contentType = ContentType('application', 'javascript');
            break;
          case 'css':
            request.response.headers.contentType = ContentType('text', 'css');
            break;
          case 'json':
            request.response.headers.contentType = ContentType.json;
            break;
          case 'otf':
            request.response.headers.set('Content-Type', 'font/otf');
            break;
          case 'ttf':
            request.response.headers.set('Content-Type', 'font/ttf');
            break;
          case 'woff':
            request.response.headers.set('Content-Type', 'font/woff');
            break;
          case 'woff2':
            request.response.headers.set('Content-Type', 'font/woff2');
            break;
          case 'png':
            request.response.headers.contentType = ContentType('image', 'png');
            break;
          case 'jpg':
          case 'jpeg':
            request.response.headers.contentType = ContentType('image', 'jpeg');
            break;
          case 'svg':
            request.response.headers.contentType = ContentType('image', 'svg+xml');
            break;
          case 'wasm':
            request.response.headers.set('Content-Type', 'application/wasm');
            break;
        }
        await file.openRead().pipe(request.response);
      } else {
        // Fallback to index.html for Single Page Application
        final indexFile = File('build/web/index.html');
        request.response.headers.contentType = ContentType.html;
        await indexFile.openRead().pipe(request.response);
      }
    } catch (e) {
      print('Error serving request: $e');
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }
}
