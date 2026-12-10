// The link between this app and the lock module (packages/goplay_lock, copied from goplay-lock as it is).
// Copied from the child pairing module (goplay-pairing/lib/guard.dart).
import 'dart:convert';
import 'dart:io';

import 'package:goplay_lock/goplay_lock.dart';

import 'api.dart';

class Guard {
  /// After POST /child/connect: save the session, start the guard and give it the first policy.
  /// From then on the Kotlin PolicySync (android/.../PolicySync.kt, started by GoPlayApp) asks GET /child/policy every few seconds.
  static Future<void> start(String deviceToken, Map<String, dynamic>? policy) async {
    await GoplayLock.start(deviceToken: deviceToken, apiUrl: apiUrl);
    if (policy != null) await GoplayLock.savePolicy(jsonEncode(policy));
  }

  /// Every app start on a child phone: give the lock module the server address found just now.
  /// The laptop's address can change (another Wi-Fi, a hotspot); without this the phone keeps
  /// asking the old address and the parent's locks never arrive.
  static Future<void> refreshServer(String deviceToken) async {
    if (apiUrl.isEmpty || apiUrl == 'test') return;
    await GoplayLock.start(deviceToken: deviceToken, apiUrl: apiUrl);
  }

  /// Reset (test): stop the guard and forget the session on this phone.
  static Future<void> stop() => GoplayLock.stop();

  /// The 6 permissions, as true / false.
  static Future<Map<String, bool>> permissions() => GoplayLock.status();

  /// POST /child/protection: the parent's app can show "✓ Protected" or "Setup not finished".
  static Future<void> report(String deviceToken, Map<String, bool> perms) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.postUrl(Uri.parse('$apiUrl/child/protection'));
      req.headers.contentType = ContentType.json;
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $deviceToken');
      req.write(
        jsonEncode({
          for (final k in ['accessibility', 'usage', 'overlay', 'battery', 'notifications', 'admin'])
            k: perms[k] == true,
        }),
      );
      await (await req.close().timeout(const Duration(seconds: 10))).drain<void>();
    } catch (_) {
      // offline: the next change reports again
    } finally {
      client.close();
    }
  }
}
