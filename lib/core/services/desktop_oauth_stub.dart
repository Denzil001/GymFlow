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

bool get isDesktopOAuthPlatform => false;

Future<DesktopOAuthSession> startDesktopLoopbackOAuth({
  int preferredPort = 3000,
  Duration timeout = const Duration(minutes: 3),
}) {
  throw UnsupportedError('Desktop loopback OAuth is only supported on dart:io platforms.');
}
