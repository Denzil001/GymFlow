import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymflow/core/services/desktop_oauth.dart';

void main() {
  test('Desktop loopback OAuth ignores favicon and captures PKCE callback code', () async {
    final oauth = await startDesktopLoopbackOAuth(
      preferredPort: 0,
      timeout: const Duration(seconds: 5),
    );
    expect(oauth.redirectUri.scheme, 'http');
    expect(oauth.redirectUri.host, 'localhost');
    expect(oauth.redirectUri.path, '/login-callback');

    final httpClient = HttpClient();
    try {
      final favReq = await httpClient.getUrl(
        oauth.redirectUri.replace(path: '/favicon.ico'),
      );
      final favRes = await favReq.close();
      expect(favRes.statusCode, HttpStatus.notFound);
      await favRes.drain<void>();

      final cbReq = await httpClient.getUrl(
        oauth.redirectUri.replace(queryParameters: {'code': 'pkce_test_123'}),
      );
      final cbRes = await cbReq.close();
      expect(cbRes.statusCode, HttpStatus.ok);
      final body = await cbRes.transform(utf8.decoder).join();
      expect(body, contains('Signed in to GymFlow'));

      final receivedUri = await oauth.waitForCallback;
      expect(receivedUri.queryParameters['code'], 'pkce_test_123');
    } finally {
      httpClient.close(force: true);
      await oauth.close();
    }
  });
}
