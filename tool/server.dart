import 'dart:convert';
import 'dart:io';

void main() async {
  final port = 8080;
  final scriptFile = File(Platform.script.toFilePath());
  final scriptDir = scriptFile.parent;
  final projectDir = scriptDir.path.endsWith('tool') ? scriptDir.parent : scriptDir;
  final webDirPath = '${projectDir.path}/build/web';
  final webDir = Directory(webDirPath);

  if (!await webDir.exists()) {
    print('ERROR: Web build directory not found at $webDirPath');
    exit(1);
  }

  print('Serving web build from: ${webDir.absolute.path}');
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print('HTTP Server listening on http://localhost:$port');

  await for (HttpRequest request in server) {
    try {
      request.response.headers.add('Access-Control-Allow-Origin', '*');
      request.response.headers.add('Access-Control-Allow-Methods', 'GET, HEAD, POST, PUT, DELETE, OPTIONS');
      request.response.headers.add('Access-Control-Allow-Headers', '*');

      if (request.method == 'OPTIONS') {
        request.response.statusCode = HttpStatus.ok;
        await request.response.close();
        continue;
      }

      var path = request.uri.path;

      // Built-in Realtime Database Endpoint for Local Cross-Browser Sync (Chrome <-> Edge <-> Mobile)
      if (path.startsWith('/tournaments/')) {
        final dataDir = Directory('${projectDir.path}/.data/tournaments');
        if (!await dataDir.exists()) {
          await dataDir.create(recursive: true);
        }

        final subPath = path.substring('/tournaments/'.length);
        if (subPath.contains('/players/')) {
          final parts = subPath.split('/players/');
          final roomId = parts[0].replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
          final targetFile = File('${dataDir.path}/$roomId.json');

          if (request.method == 'PUT' || request.method == 'POST') {
            final content = await utf8.decoder.bind(request).join();
            try {
              final playerMap = json.decode(content);
              Map<String, dynamic> currentData = {};
              if (await targetFile.exists()) {
                currentData = json.decode(await targetFile.readAsString());
              }
              final List<dynamic> players = (currentData['players'] as List<dynamic>?) ?? [];
              final pId = playerMap['id'];
              final existingIndex = players.indexWhere((p) => p is Map && p['id'] == pId);
              if (existingIndex != -1) {
                players[existingIndex] = playerMap;
              } else {
                players.add(playerMap);
              }
              currentData['players'] = players;
              await targetFile.writeAsString(json.encode(currentData));
            } catch (_) {}
            request.response.headers.contentType = ContentType.json;
            request.response.statusCode = HttpStatus.ok;
            request.response.write(content);
            await request.response.close();
            continue;
          }
        } else {
          final cleanFileName = subPath.replaceAll(RegExp(r'[^a-zA-Z0-9_\-\.]'), '_');
          final targetFile = File('${dataDir.path}/$cleanFileName');

          if (request.method == 'GET') {
            request.response.headers.contentType = ContentType.json;
            if (await targetFile.exists()) {
              await targetFile.openRead().pipe(request.response);
            } else {
              request.response.statusCode = HttpStatus.ok;
              request.response.write('null');
              await request.response.close();
            }
            continue;
          } else if (request.method == 'PUT' || request.method == 'POST') {
            final content = await utf8.decoder.bind(request).join();
            await targetFile.writeAsString(content);
            request.response.headers.contentType = ContentType.json;
            request.response.statusCode = HttpStatus.ok;
            request.response.write(content);
            await request.response.close();
            continue;
          }
        }
      }
      if (path == '/' || path.isEmpty) {
        path = '/index.html';
      }

      var cleanPath = path.startsWith('/') ? path.substring(1) : path;
      var file = File('$webDirPath/$cleanPath');

      if (!await file.exists()) {
        // Handle flutter_service_worker.js
        if (cleanPath.startsWith('flutter_service_worker.js')) {
          request.response.headers.contentType = ContentType('application', 'javascript');
          if (request.method != 'HEAD') {
            request.response.write('// No-op service worker\nself.addEventListener("install", () => self.skipWaiting());');
          }
          await request.response.close();
          continue;
        }

        // Font location fallback
        if (cleanPath.endsWith('.otf') || cleanPath.endsWith('.ttf')) {
          var fontName = cleanPath.split('/').last;
          var altFont1 = File('$webDirPath/assets/fonts/$fontName');
          var altFont2 = File('$webDirPath/fonts/$fontName');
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

        if (request.method == 'HEAD') {
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
        } else {
          await file.openRead().pipe(request.response);
        }
      } else {
        // Navigation route SPA fallback vs missing asset 404
        final hasExtension = cleanPath.contains('.') && !cleanPath.endsWith('.html');
        if (hasExtension) {
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        } else {
          final indexFile = File('$webDirPath/index.html');
          request.response.headers.contentType = ContentType.html;
          if (request.method == 'HEAD') {
            request.response.statusCode = HttpStatus.ok;
            await request.response.close();
          } else {
            await indexFile.openRead().pipe(request.response);
          }
        }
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
