// Talks to the real goplay-backend.
// Build with: --dart-define=API_URL=http://192.168.1.13:5000/api/v1
import 'dart:convert';
import 'dart:io';

const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://192.168.1.13:5000/api/v1');

/// The test parent account (same as goplay-backend/prisma/seed.js). Test values only.
const _testEmail = 'parent.test@goplay.local';
const _testPassword = 'GoPlayTest2026';

class ApiError implements Exception {
  final int status;
  final String code;
  final String message;
  ApiError(this.status, this.code, this.message);

  /// A short line for the parent.
  String get friendly => switch (code) {
    'NETWORK' => "Can't reach the GoPlay server. Check the Wi-Fi and that the server is running.",
    'NO_DEVICE' => "Adam's phone isn't connected yet.",
    'NOT_LOCKED' => 'The phone is already open.',
    _ => message,
  };

  @override
  String toString() => '$code: $message';
}

class Child {
  final String id, name, character;
  Child(this.id, this.name, this.character);
  factory Child.fromJson(Map<String, dynamic> j) =>
      Child(j['id'] as String, j['name'] as String, j['character'] as String? ?? 'k1_boy_yellow');
}

class Device {
  final String id, model;
  final String? androidVersion;
  final bool protectionOk;
  Device(this.id, this.model, this.androidVersion, this.protectionOk);
  factory Device.fromJson(Map<String, dynamic> j) =>
      Device(j['id'] as String, j['model'] as String, j['androidVersion'] as String?, j['protectionOk'] == true);

  /// "Samsung SM-T585 · Android 8.1.0" (Android gives the maker in small letters: "samsung")
  String get details {
    final m = model.isEmpty ? model : model[0].toUpperCase() + model.substring(1);
    return androidVersion == null ? m : '$m · Android $androidVersion';
  }
}

class PairingCode {
  final String code, qr;
  final DateTime expiresAt;
  PairingCode(this.code, this.qr, this.expiresAt);
}

/// GET /children/:id/screen-time (only what these screens use).
class ScreenTime {
  final String lockState; // OPEN | TIME_UP | SCHEDULE | MANUAL | NO_PHONE
  final DateTime? lockedUntil;
  final bool delivered;
  final int usedMin, limitMin, earnedMin, allowedMin;
  final int schoolDayLimitMin, weekendLimitMin, unlockMinutes, maxEarnedPerDayMin;
  final List<String> scheduleNames;
  final Device? device;

  ScreenTime.fromJson(Map<String, dynamic> j)
    : lockState = j['lockState'] as String,
      lockedUntil = j['lockedUntil'] == null ? null : DateTime.parse(j['lockedUntil'] as String).toLocal(),
      delivered = j['delivered'] == true,
      usedMin = j['today']['usedMin'] as int,
      limitMin = j['today']['limitMin'] as int,
      earnedMin = j['today']['earnedMin'] as int,
      allowedMin = j['today']['allowedMin'] as int,
      schoolDayLimitMin = j['rules']['schoolDayLimitMin'] as int,
      weekendLimitMin = j['rules']['weekendLimitMin'] as int,
      unlockMinutes = j['rules']['unlockMinutes'] as int,
      maxEarnedPerDayMin = j['rules']['maxEarnedPerDayMin'] as int,
      scheduleNames = [for (final s in j['schedules'] as List) s['name'] as String],
      device = j['device'] == null ? null : Device.fromJson(j['device'] as Map<String, dynamic>);

  bool get lockedByParent => lockState == 'MANUAL';
}

class Api {
  static String? _token;
  static Child? child;

  /// "I'm a Parent": log in to the test account and get Adam (created the first time).
  static Future<Child> start() async {
    if (_token == null) {
      final creds = {'email': _testEmail, 'password': _testPassword};
      Map<String, dynamic> res;
      try {
        res = await _call('POST', '/auth/login', creds);
      } on ApiError catch (e) {
        if (e.status != 404) rethrow; // no account yet → make it
        await _call('POST', '/auth/register', {'name': 'Test Parent', ...creds});
        res = await _call('POST', '/auth/login', creds);
      }
      _token = res['data']['token'] as String;
    }
    final kids = (await _call('GET', '/children'))['data'] as List;
    final adam = kids.isNotEmpty
        ? kids.first as Map<String, dynamic>
        : (await _call('POST', '/children', {'name': 'Adam', 'ageGroup': 'A8_9', 'character': 'k1_boy_yellow'}))['data']
              as Map<String, dynamic>;
    return child = Child.fromJson(adam);
  }

  static String get _cid => child!.id;

  static Future<PairingCode> newCode() async {
    final d = (await _call('POST', '/children/$_cid/pairing-code'))['data'] as Map<String, dynamic>;
    return PairingCode(d['code'] as String, d['qr'] as String, DateTime.parse(d['expiresAt'] as String).toLocal());
  }

  static Future<List<Device>> devices() async => [
    for (final d in (await _call('GET', '/children/$_cid/devices'))['data'] as List) Device.fromJson(d as Map<String, dynamic>),
  ];

  static Future<void> unpair(String deviceId) => _call('DELETE', '/devices/$deviceId');

  /// Test reset (the "<" after pairing): open the lock, disconnect Adam's phone, so the next
  /// "I'm a Parent" shows a fresh QR. The child phone sees 401 DEVICE_REVOKED and stops its lock.
  static Future<void> reset() async {
    try {
      await unlock();
    } on ApiError catch (e) {
      if (e.code != 'NOT_LOCKED') rethrow;
    }
    for (final d in await devices()) {
      await unpair(d.id);
    }
  }

  static Future<ScreenTime> screenTime() async =>
      ScreenTime.fromJson((await _call('GET', '/children/$_cid/screen-time'))['data'] as Map<String, dynamic>);

  /// [minutes] 30, 60 or null (until unlocked)
  static Future<void> lock(int? minutes) => _call('POST', '/children/$_cid/lock', {'minutes': minutes});

  static Future<void> unlock() => _call('DELETE', '/children/$_cid/lock');

  static final _client = HttpClient()..connectionTimeout = const Duration(seconds: 8);

  static Future<Map<String, dynamic>> _call(String method, String path, [Map<String, dynamic>? body]) async {
    try {
      final req = await _client.openUrl(method, Uri.parse('$apiUrl$path'));
      if (_token != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final res = await req.close().timeout(const Duration(seconds: 12));
      final text = await res.transform(utf8.decoder).join();
      final json = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300) return json;
      if (res.statusCode == 401 && path != '/auth/login') _token = null; // token too old → log in again next time
      final err = json['error'] as Map<String, dynamic>?;
      throw ApiError(
        res.statusCode,
        err?['code'] as String? ?? 'HTTP_${res.statusCode}',
        err?['message'] as String? ?? json['message'] as String? ?? 'Something went wrong',
      );
    } on ApiError {
      rethrow;
    } catch (_) {
      throw ApiError(0, 'NETWORK', 'No connection');
    }
  }
}
