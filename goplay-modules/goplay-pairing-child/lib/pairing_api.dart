// Pairing: the child's phone joins the parent with a 6-digit code (C-01 → POST /child/connect).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'guard.dart';

/// Where the GoPlay server is. Empty = test mode: a small fake server inside the app
/// (goplay-backend has no POST /child/connect yet). For the real server build with:
///   flutter build apk --dart-define=API_URL=http://192.168.1.10:3000/api/v1
const apiUrl = String.fromEnvironment('API_URL');
bool get testMode => apiUrl.isEmpty;

/// The phone now belongs to a child: what POST /child/connect gives back. Saved on the phone.
class Pairing {
  final String deviceToken, deviceId, childName, character, kidsCallMe;
  const Pairing({
    required this.deviceToken,
    required this.deviceId,
    required this.childName,
    required this.character,
    required this.kidsCallMe,
  });

  /// From the server answer: { data: { deviceToken, deviceId, child, policy } }.
  factory Pairing.fromServer(Map<String, dynamic> data) {
    final child = data['child'] as Map<String, dynamic>;
    final parent = (data['policy'] as Map<String, dynamic>?)?['parent'] as Map<String, dynamic>?;
    return Pairing(
      deviceToken: data['deviceToken'] as String,
      deviceId: data['deviceId'] as String,
      childName: child['name'] as String,
      character: child['character'] as String? ?? 'k1_boy_yellow',
      kidsCallMe: parent?['kidsCallMe'] as String? ?? 'Mum',
    );
  }

  Map<String, dynamic> toJson() =>
      {'deviceToken': deviceToken, 'deviceId': deviceId, 'childName': childName, 'character': character, 'kidsCallMe': kidsCallMe};

  factory Pairing.fromJson(Map<String, dynamic> j) => Pairing(
        deviceToken: j['deviceToken'] as String,
        deviceId: j['deviceId'] as String,
        childName: j['childName'] as String,
        character: j['character'] as String,
        kidsCallMe: j['kidsCallMe'] as String,
      );
}

/// Why connecting failed. [code] is the server's error code (07 · API Contract).
class PairError implements Exception {
  final String code; // CODE_INVALID, CODE_EXPIRED, DEVICE_ALREADY_PAIRED, TOO_MANY_REQUESTS, NETWORK, SERVER_ERROR
  final Duration? retryAfter;
  const PairError(this.code, {this.retryAfter});

  /// What the child reads under the boxes (C-01x).
  String get message => switch (code) {
        'CODE_INVALID' => "This code doesn't work. Check it on your parent's phone.",
        'CODE_EXPIRED' => 'This code expired. Ask for a new one.',
        'DEVICE_ALREADY_PAIRED' => 'You already have a phone connected. Ask your parent to unpair it first.',
        'TOO_MANY_REQUESTS' => 'Too many tries. Wait 15 minutes.',
        'NETWORK' => 'No internet. Check the Wi-Fi and try again.',
        _ => 'Something went wrong. Try again.',
      };
}

/// The code inside the QR from the parent's P-11: "goplay://pair?code=482910" (or just "482910").
String? codeFromQr(String raw) {
  final s = raw.trim();
  final six = RegExp(r'^\d{6}$');
  if (six.hasMatch(s)) return s;
  final uri = Uri.tryParse(s);
  if (uri == null || uri.scheme != 'goplay' || uri.host != 'pair') return null;
  final code = uri.queryParameters['code'];
  return code != null && six.hasMatch(code) ? code : null;
}

class PairingApi {
  /// POST /child/connect { code, model, androidVersion, fcmToken } → the phone is the child's now.
  static Future<Pairing> connect(String code) async {
    final info = await Device.info();
    final body = {'code': code, 'model': info['model'], 'androidVersion': info['androidVersion'], 'fcmToken': null};
    final res = testMode ? await _FakeServer.connect(body) : await _post('/child/connect', body);
    final data = res['data'] as Map<String, dynamic>;
    final p = Pairing.fromServer(data);
    // Real server: hand the session and the first policy to the lock module, so the parent can lock this phone.
    if (!testMode) await Guard.start(p.deviceToken, data['policy'] as Map<String, dynamic>?);
    return p;
  }

  static Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.parse('$apiUrl$path'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final text = await res.transform(utf8.decoder).join();
      final json = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300) return json;
      final code = (json['error'] as Map?)?['code'] as String? ?? 'SERVER_ERROR';
      final retry = int.tryParse(res.headers.value('retry-after') ?? '');
      throw PairError(code, retryAfter: retry == null ? null : Duration(seconds: retry));
    } on PairError {
      rethrow;
    } catch (_) {
      throw const PairError('NETWORK'); // no Wi-Fi, server off, timeout
    } finally {
      client.close();
    }
  }
}

/// Plays the server until POST /child/connect exists in goplay-backend: same answers, same errors.
/// Test codes: 482910 = works (Adam, Mum) · 111111 = expired · 222222 = already has a phone · others = wrong.
/// 10 wrong codes in 15 minutes = too many tries (like the server: 10 / 15 min).
class _FakeServer {
  static final _tries = <DateTime>[];

  static Future<Map<String, dynamic>> connect(Map<String, dynamic> body) async {
    await Future.delayed(const Duration(milliseconds: 700)); // feels like the network
    final now = DateTime.now();
    _tries.removeWhere((t) => now.difference(t) > const Duration(minutes: 15));
    if (_tries.length >= 10) {
      throw PairError('TOO_MANY_REQUESTS', retryAfter: _tries.first.add(const Duration(minutes: 15)).difference(now));
    }
    switch (body['code']) {
      case '482910':
        return {
          'data': {
            'deviceToken': 'test-device-token',
            'deviceId': 'test-device-1',
            'child': {'id': 'test-child-1', 'name': 'Adam', 'character': 'k1_boy_yellow'},
            'policy': {
              'parent': {'kidsCallMe': 'Mum', 'phone': '+201001234567'},
            },
          },
        };
      case '111111':
        _tries.add(now);
        throw const PairError('CODE_EXPIRED');
      case '222222':
        throw const PairError('DEVICE_ALREADY_PAIRED');
      default:
        _tries.add(now);
        throw const PairError('CODE_INVALID');
    }
  }
}

/// Saves the pairing on the phone, so the next launch goes straight to "Hi Adam!".
class Store {
  static Future<Pairing?> load() async {
    final raw = await Device.read('pairing');
    if (raw == null) return null;
    try {
      return Pairing.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(Pairing p) => Device.write('pairing', jsonEncode(p.toJson()));
  static Future<void> clear() => Device.write('pairing', null);
}

/// The Kotlin side (MainActivity.kt): phone model, Settings page, saved values.
class Device {
  static const _ch = MethodChannel('goplay/device');

  static Future<Map<String, dynamic>> info() async =>
      Map<String, dynamic>.from(await _ch.invokeMethod<Map>('info') ?? const {});
  static Future<void> openAppSettings() => _ch.invokeMethod('openAppSettings');
  static Future<String?> read(String key) => _ch.invokeMethod<String>('read', {'key': key});
  static Future<void> write(String key, String? value) => _ch.invokeMethod('write', {'key': key, 'value': value});
}
