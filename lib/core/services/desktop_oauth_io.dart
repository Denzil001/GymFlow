import 'dart:async';
import 'dart:io';

class DesktopOAuthSession {
  final Uri redirectUri;
  final Future<Uri> waitForCallback;
  final Future<void> Function() close;

  const DesktopOAuthSession({
    required this.redirectUri,
    required this.waitForCallback,
    required this.close,
  });
}

bool get isDesktopOAuthPlatform =>
    Platform.isWindows || Platform.isMacOS || Platform.isLinux;

HttpServer? _activeLoopbackServer;

Future<DesktopOAuthSession> startDesktopLoopbackOAuth({
  int preferredPort = 3000,
  Duration timeout = const Duration(minutes: 3),
}) async {
  // Close any stale listener from a cancelled sign-in attempt before binding again.
  final previous = _activeLoopbackServer;
  _activeLoopbackServer = null;
  if (previous != null) {
    await previous.close(force: true);
  }

  HttpServer server;
  if (preferredPort > 0) {
    try {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, preferredPort);
    } on SocketException {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
  } else {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  }
  _activeLoopbackServer = server;

  final redirectUri = Uri(
    scheme: 'http',
    host: 'localhost',
    port: server.port,
    path: '/login-callback',
  );

  final completer = Completer<Uri>();
  late final StreamSubscription<HttpRequest> sub;

  Future<void> cleanup() async {
    if (identical(_activeLoopbackServer, server)) {
      _activeLoopbackServer = null;
    }
    await sub.cancel();
    await server.close(force: true);
  }

  sub = server.listen(
    (request) async {
      final path = request.uri.path;
      if (path == '/favicon.ico') {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final qp = request.uri.queryParameters;
      final isCallbackPath = path == '/login-callback' ||
          qp.containsKey('code') ||
          qp.containsKey('error') ||
          qp.containsKey('error_description') ||
          qp.containsKey('access_token');

      if (!isCallbackPath) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        return;
      }

      final hasError = qp.containsKey('error') || qp.containsKey('error_description');
      final title = hasError ? 'Sign-in Failed' : 'Signed in to GymFlow';
      final message = hasError
          ? (qp['error_description'] ?? qp['error'] ?? 'Authentication error.')
          : 'Authentication complete. You can close this browser tab and return to GymFlow.';

      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.html;
      request.response.write('''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <title>$title</title>
  <style>
    body { margin: 0; font-family: system-ui, -apple-system, sans-serif; background: #0c0c0c; color: #fff; display: grid; place-items: center; min-height: 100vh; }
    .card { background: #1c1b1b; border: 1px solid #262626; border-radius: 12px; padding: 28px 32px; max-width: 420px; text-align: center; }
    h1 { font-size: 20px; margin: 0 0 10px; }
    p { font-size: 14px; color: #c4c7c8; line-height: 1.5; margin: 0; }
  </style>
</head>
<body>
  <div class="card">
    <h1>$title</h1>
    <p>$message</p>
  </div>
  <script>try { window.close(); } catch (_) {}</script>
</body>
</html>
''');
      await request.response.close();

      if (!completer.isCompleted) {
        completer.complete(redirectUri.replace(queryParameters: qp));
      }
      await cleanup();
    },
    onError: (Object error, StackTrace st) {
      if (!completer.isCompleted) {
        completer.completeError(error, st);
      }
    },
  );

  final waitFuture = completer.future.timeout(
    timeout,
    onTimeout: () async {
      await cleanup();
      throw TimeoutException('Google sign-in timed out before completing in the browser.');
    },
  );

  return DesktopOAuthSession(
    redirectUri: redirectUri,
    waitForCallback: waitFuture,
    close: cleanup,
  );
}
