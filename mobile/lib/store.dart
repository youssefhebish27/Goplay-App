// Small key-value storage on the phone (Android SharedPreferences through MainActivity.kt).
// Keeps: the language, the login token and whether the onboarding was seen.
import 'package:flutter/services.dart';

class Store {
  static const _ch = MethodChannel('goplay_test/store');

  static Future<String?> get(String key) => _ch.invokeMethod<String>('get', {'key': key});
  static Future<void> set(String key, String value) => _ch.invokeMethod('set', {'key': key, 'value': value});
  static Future<void> remove(String key) => _ch.invokeMethod('remove', {'key': key});
}

/// The phone itself (MainActivity.kt): model + Android version, and the app's Settings page.
class PhoneInfo {
  static const _ch = MethodChannel('goplay_test/device');

  static Future<(String model, String androidVersion)> get() async {
    final m = Map<String, dynamic>.from(await _ch.invokeMethod<Map>('info') ?? const {});
    return (m['model'] as String? ?? 'Android phone', m['androidVersion'] as String? ?? '');
  }

  static Future<void> openAppSettings() => _ch.invokeMethod('openAppSettings');

  /// P-04 "Open email app": the phone's mail app (false when there is none).
  static Future<bool> openEmailApp() async => await _ch.invokeMethod<bool>('openEmailApp') ?? false;
}

/// Children who use this phone (P-12 Child Mode). Their setup is finished, so log in opens Home, not Connect.
class ChildModeStore {
  static Future<void> start(String childId) => Store.set('childMode:$childId', '1');
  static Future<bool> uses(String childId) async => await Store.get('childMode:$childId') == '1';
  static Future<void> stop(String childId) => Store.remove('childMode:$childId');
}

/// App links like goplay://reset?token=… (the button in the reset email, P-04m → P-05).
class AppLink {
  static const _ch = MethodChannel('goplay_test/link');

  /// The link that opened the app (once; null when it was opened normally).
  static Future<Uri?> initial() async {
    final s = await _ch.invokeMethod<String>('initial');
    return s == null ? null : Uri.tryParse(s);
  }

  /// Links that arrive while the app is already open.
  static void listen(void Function(Uri link) onLink) => _ch.setMethodCallHandler((call) async {
    if (call.method == 'link' && call.arguments is String) {
      final u = Uri.tryParse(call.arguments as String);
      if (u != null) onLink(u);
    }
  });

  /// The reset token inside a goplay://reset?token=… link.
  static String? resetToken(Uri? u) =>
      u != null && u.scheme == 'goplay' && u.host == 'reset' ? u.queryParameters['token'] : null;
}
