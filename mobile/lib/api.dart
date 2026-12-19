// Talks to the real goplay-backend.
// Build with: --dart-define=API_URL=http://<laptop IP>:5000/api/v1
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart' show AppLifecycleListener;

import 'guard.dart';
import 'lang.dart';
import 'server.dart';
import 'live.dart';
import 'store.dart';

/// The app finds the server on the Wi-Fi by itself (server.dart); --dart-define=API_URL is only the first guess.
String get apiUrl => Server.url;

class ApiError implements Exception {
  final int status;
  final String code;
  final String message;
  final Map<String, dynamic> details;
  ApiError(this.status, this.code, this.message, [this.details = const {}]);

  /// Seconds to wait (429 TOO_MANY_ATTEMPTS / TOO_MANY_REQUESTS / PIN_LOCKED).
  int get retryAfterSec => (details['retryAfterSec'] as num?)?.toInt() ?? 60;

  /// A short line for the parent, in the app's language.
  String get friendly => switch (code) {
    'NETWORK' => tr(
      "Can't reach the GoPlay server. Check the Wi-Fi and that the server is running.",
      'مش قادرين نوصل لسيرفر GoPlay. اتأكد من الواي فاي وإن السيرفر شغال.',
    ),
    'SERVER_ERROR' => tr('Something went wrong. Try again.', 'حصلت مشكلة. جرّب تاني.'),
    _ when Lang.ar => _arabic[code] ?? 'حصلت مشكلة. جرّب تاني.',
    _ => message, // the server writes it in English
  };

  /// The server's error codes in Arabic (the server only speaks English).
  static const _arabic = {
    'ALREADY_LOCKED': 'التليفون مقفول بالفعل دلوقتي.',
    'BAD_DATE': 'ينفع النهارده أو امبارح بس.',
    'CATEGORY_NOT_FOUND': 'الاهتمام ده مش موجود.',
    'CHILD_NOT_FOUND': 'الطفل ده مش موجود.',
    'CODE_EXPIRED': 'الكود ده خلص وقته. اطلب واحد جديد.',
    'CODE_INVALID': 'الكود ده مش صح.',
    'DEVICE_ALREADY_PAIRED': 'الطفل ده عنده تليفون متوصل بالفعل.',
    'DEVICE_NOT_FOUND': 'التليفون ده مش موجود.',
    'DEVICE_REVOKED': 'التليفون ده اتفصل.',
    'EMAIL_NOT_FOUND': 'مفيش حساب GoPlay بالإيميل ده.',
    'FORBIDDEN': 'مش مسموحلك تعمل ده.',
    'GOOGLE_MISMATCH': 'استخدم حساب جوجل اللي بتدخل بيه GoPlay.',
    'GOOGLE_NOT_SET': 'الدخول بجوجل لسه مش متجهز على السيرفر.',
    'GOOGLE_TOKEN_INVALID': 'الدخول بجوجل مانفعش. جرّب تاني.',
    'GOOGLE_UNREACHABLE': 'مش قادرين نوصل لجوجل. جرّب تاني.',
    'HAS_PASSWORD': 'الحساب ده عنده كلمة سر بالفعل. غيّرها بدل ما تعمل جديدة.',
    'NOT_LOCKED': 'التليفون مش مقفول.',
    'NO_DEVICE': 'لسه مفيش تليفون متوصل.',
    'NO_PASSWORD': 'الحساب ده بيدخل بجوجل، ومالوش كلمة سر.',
    'PARENT_NOT_FOUND': 'الحساب ده مش موجود.',
    'PHONE_EXISTS': 'رقم التليفون ده مستخدم في حساب تاني.',
    'PIN_EXISTS': 'عندك PIN بالفعل.',
    'PIN_LOCKED': 'الـ PIN اتكتب غلط كذا مرة. استنى دقيقة.',
    'PIN_NOT_SET': 'اعمل PIN الأهل الأول.',
    'PIN_WRONG': 'الـ PIN غلط.',
    'RESET_LINK_INVALID': 'اللينك ده خلص وقته. اطلب واحد جديد.',
    'RESET_LINK_USED': 'اللينك ده اتستخدم قبل كده. ادخل بكلمة السر الجديدة.',
    'SCHEDULE_NOT_FOUND': 'الميعاد ده مش موجود.',
    'TOKEN_REVOKED': 'كلمة السر اتغيّرت. ادخل تاني.',
    'TOO_MANY_SCHEDULES': 'وصلت لأكتر عدد من المواعيد.',
    'UNAUTHORIZED': 'لازم تدخل تاني.',
    'VALIDATION_ERROR': 'في بيانات مش مظبوطة. راجعها وجرّب تاني.',
    'WEAK_PIN': 'اختار PIN أصعب شوية.',
    'WRONG_PASSWORD': 'كلمة السر غلط.',
    'WRONG_PIN': 'الـ PIN الحالي غلط.',
    'TOO_MANY_REQUESTS': 'طلبات كتير. جرّب تاني بعد شوية.',
    'AUTH_RATE_LIMIT': 'محاولات دخول كتير. جرّب تاني بعد دقيقة.',
  };

  @override
  String toString() => '$code: $message';
}

/// What the child phone learns after connecting (C-01s "Hi Ali!"). Saved on the phone while it is connected.
class ChildLink {
  final String deviceToken, deviceId, childName, kidsCallMe;
  final String? character; // null until the child picks his hero
  final int todayLimitMin;
  const ChildLink({
    required this.deviceToken,
    required this.deviceId,
    required this.childName,
    required this.character,
    required this.kidsCallMe,
    required this.todayLimitMin,
  });

  /// From the server answer: { deviceToken, deviceId, child, policy }.
  factory ChildLink.fromServer(Map<String, dynamic> d) {
    final child = d['child'] as Map<String, dynamic>;
    final policy = d['policy'] as Map<String, dynamic>?;
    final parent = policy?['parent'] as Map<String, dynamic>?;
    return ChildLink(
      deviceToken: d['deviceToken'] as String,
      deviceId: d['deviceId'] as String,
      childName: child['name'] as String,
      character: child['character'] as String?,
      kidsCallMe: parent?['kidsCallMe'] as String? ?? tr('Mum', 'ماما'),
      todayLimitMin: policy?['todayLimitMin'] as int? ?? 180,
    );
  }

  Map<String, dynamic> toJson() => {
    'deviceToken': deviceToken,
    'deviceId': deviceId,
    'childName': childName,
    'character': character,
    'kidsCallMe': kidsCallMe,
    'todayLimitMin': todayLimitMin,
  };

  factory ChildLink.fromJson(Map<String, dynamic> j) => ChildLink(
    deviceToken: j['deviceToken'] as String,
    deviceId: j['deviceId'] as String,
    childName: j['childName'] as String,
    character: j['character'] as String?,
    kidsCallMe: j['kidsCallMe'] as String,
    todayLimitMin: j['todayLimitMin'] as int? ?? 180,
  );

  /// The phone stays connected after the app closes: the next launch opens "Hi Ali!" again.
  static Future<ChildLink?> load() async {
    final raw = await Store.get('pairing');
    if (raw == null) return null;
    try {
      return ChildLink.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> save() async {
    await Store.set('pairing', jsonEncode(toJson()));
    await Store.set('childPhone', '1'); // this is a child's phone: if the parent disconnects it, show the QR again
  }

  /// The parent disconnected this phone before: it waits for a new QR (not the parent's welcome).
  static Future<bool> wasChildPhone() async => await Store.get('childPhone') == '1';

  ChildLink withCharacter(String c) => ChildLink(
    deviceToken: deviceToken,
    deviceId: deviceId,
    childName: childName,
    character: c,
    kidsCallMe: kidsCallMe,
    todayLimitMin: todayLimitMin,
  );
  static Future<void> clear() => Store.remove('pairing');
}

/// GET /me
class Me {
  final String id, name, email;
  final String? phone, kidsCallMe;
  final bool hasPin;
  final bool hasPassword; // false = the account logs in with Google only
  final String step; // PIN · CHILD · RULES · CONNECT · DONE
  final String? setupChildId;
  Me.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      email = j['email'] as String,
      phone = j['phone'] as String?,
      kidsCallMe = j['kidsCallMe'] as String?,
      hasPin = j['hasPin'] == true,
      hasPassword = j['hasPassword'] != false,
      step = j['setup']['step'] as String,
      setupChildId = j['setup']['childId'] as String?;
}

class Child {
  final String id, name, ageGroup;
  final String? character; // null until the child picks his hero
  final List<String> interests;
  Child(this.id, this.name, this.ageGroup, this.character, this.interests);
  factory Child.fromJson(Map<String, dynamic> j) => Child(
    j['id'] as String,
    j['name'] as String,
    j['ageGroup'] as String,
    j['character'] as String?,
    [for (final i in (j['interests'] as List? ?? [])) i as String],
  );
}

/// GET /children/:id/screen-time — what Home shows on each child's card.
class ScreenTime {
  final String lockState; // OPEN | TIME_UP | SCHEDULE | MANUAL | NO_PHONE
  final DateTime? lockedUntil;
  final String? scheduleName, scheduleEnd; // the schedule on now (Bedtime), and when it ends ("07:00")
  final DateTime? openUntil; // the parent opened the phone during that schedule until this time
  final bool delivered; // the child's phone already got the latest change
  final int usedMin, allowedMin, limitMin, extraMin; // extra = earned + added by the parent
  final int schoolDayLimitMin, weekendLimitMin;
  final List<String> schedules; // names, e.g. Bedtime
  final bool inUse; // the child is on the phone right now: the time counts down live
  final Child? child; // the same answer also brings the child and the phone, so one request fills a whole page
  final Device? device;
  ScreenTime.fromJson(Map<String, dynamic> j)
    : lockState = j['lockState'] as String,
      child = j['child'] == null ? null : Child.fromJson((j['child'] as Map).cast()),
      device = j['device'] == null ? null : Device.fromJson((j['device'] as Map).cast()),
      inUse = j['inUse'] == true,
      limitMin = (j['today'] as Map)['limitMin'] as int? ?? 0,
      extraMin = ((j['today'] as Map)['earnedMin'] as int? ?? 0) + ((j['today'] as Map)['bonusMin'] as int? ?? 0),
      schoolDayLimitMin = (j['rules'] as Map?)?['schoolDayLimitMin'] as int? ?? 180,
      weekendLimitMin = (j['rules'] as Map?)?['weekendLimitMin'] as int? ?? 180,
      schedules = [for (final x in (j['schedules'] as List? ?? const [])) (x as Map)['name'] as String],
      lockedUntil = j['lockedUntil'] == null ? null : DateTime.parse(j['lockedUntil'] as String).toLocal(),
      openUntil = j['openUntil'] == null ? null : DateTime.parse(j['openUntil'] as String).toLocal(),
      scheduleName = j['scheduleName'] as String? ?? (j['openUntil'] == null ? null : _activeNow(j)?['name'] as String?),
      scheduleEnd = _activeNow(j)?['end'] as String?,
      delivered = j['delivered'] == true,
      usedMin = (j['today'] as Map)['usedMin'] as int,
      allowedMin = (j['today'] as Map)['allowedMin'] as int;

  /// The schedule on now: the one the server names, or (opened by the parent) the one that is active.
  static Map<dynamic, dynamic>? _activeNow(Map<String, dynamic> j) => [
    for (final x in (j['schedules'] as List? ?? const []))
      if ((x as Map)['activeNow'] == true && (j['scheduleName'] == null ? j['openUntil'] != null : x['name'] == j['scheduleName']))
        x,
  ].firstOrNull;

  /// When this state ends by itself: a timed lock, or the time opened during Bedtime.
  DateTime? get changesAt => openUntil ?? lockedUntil;

  int get leftMin => (allowedMin - usedMin).clamp(0, allowedMin);
}

/// GET /home: everything on the parent's Home screen, in one answer.
class HomeData {
  final Me me;
  final List<(Child child, ScreenTime time, bool childMode)> kids; // childMode: the child uses this phone (P-12)
  final int unread;
  HomeData(this.me, this.kids, this.unread);

  /// Read while the logo plays; Home takes it, so it opens already filled.
  static HomeData? ready;
}

/// One app in "Top apps": its name, minutes and icon (PNG bytes, or null → a letter).
class AppUse {
  final String pkg, name;
  final int min;
  final Uint8List? icon;

  /// The rest of the time, not in the top 5: "Other apps".
  const AppUse.other(this.name, this.min) : pkg = otherKey, icon = null;
  static const otherKey = '~other';

  AppUse.fromJson(Map<String, dynamic> j)
    : pkg = j['pkg'] as String,
      name = j['name'] as String,
      min = j['min'] as int,
      icon = j['icon'] == null ? null : base64Decode(j['icon'] as String);
}

/// The last 7 days (oldest first), the average, and the top 5 apps today and this week.
class UsageWeek {
  final List<(DateTime, int)> days;
  final int avgMin;
  final List<AppUse> today, week;
  UsageWeek.fromJson(Map<String, dynamic> d)
    : days = [for (final x in d['days'] as List) (DateTime.parse(x['date'] as String), x['usedMin'] as int)],
      avgMin = d['avgMin'] as int,
      today = [
        for (final x in ((d['topApps'] as Map?)?['today'] as List? ?? const [])) AppUse.fromJson((x as Map).cast()),
      ],
      week = [
        for (final x in ((d['topApps'] as Map?)?['week'] as List? ?? const [])) AppUse.fromJson((x as Map).cast()),
      ];
}

/// A quiet time: the phone is locked from [start] to [end] ("21:00"–"07:00") on [days] ("SUN"…).
class Schedule {
  String? id;
  String name, icon, start, end;
  List<String> days;
  bool enabled;
  Schedule({
    this.id,
    required this.name,
    this.icon = '⏰',
    required this.days,
    required this.start,
    required this.end,
    this.enabled = true,
  });
  factory Schedule.fromJson(Map<String, dynamic> j) => Schedule(
    id: j['id'] as String,
    name: j['name'] as String,
    icon: j['icon'] as String? ?? '⏰',
    days: [for (final d in j['days'] as List) d as String],
    start: j['start'] as String,
    end: j['end'] as String,
    enabled: j['enabled'] as bool? ?? true,
  );
  Map<String, dynamic> toJson() => {
    'name': name,
    'icon': icon,
    'days': days,
    'start': start,
    'end': end,
    'enabled': enabled,
  };
}

/// One line in the bell (P-20): PROTECTION_OFF, PROTECTION_ON, DEVICE_CONNECTED …
class Notice {
  final String id, type;
  final Map<String, dynamic> data;
  final DateTime at;
  final DateTime? deletedAt;
  final bool read;
  Notice.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      type = j['type'] as String,
      data = (j['data'] as Map?)?.cast<String, dynamic>() ?? {},
      at = DateTime.parse(j['createdAt'] as String).toLocal(),
      deletedAt = j['deletedAt'] == null ? null : DateTime.parse(j['deletedAt'] as String).toLocal(),
      read = j['readAt'] != null;
}

class Device {
  final String id, model;
  final String? androidVersion;
  final bool protectionOk;
  final DateTime? lastSeenAt; // the phone checks in every 10 s while it is on and online
  Device(this.id, this.model, this.androidVersion, this.protectionOk, [this.lastSeenAt]);
  factory Device.fromJson(Map<String, dynamic> j) => Device(
    j['id'] as String,
    j['model'] as String,
    j['androidVersion'] as String?,
    j['protectionOk'] == true,
    DateTime.tryParse(j['lastSeenAt'] as String? ?? '')?.toLocal(),
  );

  /// Not heard from for 3+ minutes: the phone is off, offline, or GoPlay was removed. null = it's here.
  Duration? get away {
    final at = lastSeenAt;
    if (at == null) return null;
    final d = DateTime.now().difference(at);
    return d.inMinutes >= 3 ? d : null;
  }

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

class Rules {
  final int schoolDayLimitMin, weekendLimitMin;
  Rules(this.schoolDayLimitMin, this.weekendLimitMin);
}

class Api {
  static String? token;

  static Future<void> loadToken() async => token = await Store.get('token');

  /// The logged-in parent's id, read from the login token ({ id } in the JWT), for /parents/{id}.
  static String get parentId {
    final part = token!.split('.')[1];
    final json = utf8.decode(base64Url.decode(base64Url.normalize(part)));
    final p = jsonDecode(json) as Map<String, dynamic>;
    return (p['id'] ?? p['sub']) as String;
  }

  static Future<void> logout() async {
    Live.stop(); // no more live updates for this account
    token = null;
    HomeData.ready = null;
    await Store.remove('token');
  }

  // ---- Account (P-02) ----

  /// POST /auth/register: the whole account (phone and language too) in one request; the answer logs the parent in.
  static Future<void> register(
    String name,
    String email,
    String password, {
    required String phone,
    required String language,
  }) async => _signIn(
    await _call('POST', '/auth/register', {
      'name': name,
      'email': email,
      'password': password,
      'phone': phone,
      'language': language,
    }),
  );

  /// The answer has the token and the account ([Me]), so the next screen opens without asking again.
  static Future<Me> login(String email, String password) async {
    final res = await _call('POST', '/auth/login', {'email': email, 'password': password});
    await _signIn(res);
    return Me.fromJson(res['data']['me'] as Map<String, dynamic>);
  }

  static Future<void> _signIn(Map<String, dynamic> res) async {
    token = res['data']['token'] as String;
    HomeData.ready = null;
    await Store.set('token', token!);
  }

  /// POST /auth/google-auth — the ID token from Google's account picker; the server checks it with Google.
  /// First time: the account is made from the Google name and email.
  static Future<Me> google(String idToken) async {
    final res = await _call('POST', '/auth/google-auth', {'idToken': idToken});
    await _signIn(res);
    return Me.fromJson(res['data']['me'] as Map<String, dynamic>);
  }

  // ---- Forgot password (P-03 → P-05) ----

  /// POST /auth/forgot-password — always "sent", even for unknown emails.
  static Future<void> forgotPassword(String email) => _call('POST', '/auth/forgot-password', {'email': email});

  /// POST /auth/reset-check — the email link is still good → the account's email (else RESET_LINK_INVALID).
  static Future<String> resetCheck(String token) async =>
      (await _call('POST', '/auth/reset-check', {'token': token}))['data']['email'] as String;

  /// POST /auth/reset-password → the account's email (for P-05s → P-01).
  static Future<String> resetPassword(String token, String newPassword) async =>
      (await _call('POST', '/auth/reset-password', {'token': token, 'newPassword': newPassword}))['data']['email']
          as String;

  /// POST /parents/{id}/pin/verify — C-20 Leave Child Mode.
  static Future<void> verifyPin(String pin) => _call('POST', '/parents/$parentId/pin/verify', {'pin': pin});

  static Future<Me> me() async =>
      Me.fromJson((await _call('GET', '/parents/$parentId'))['data'] as Map<String, dynamic>);

  /// PATCH /parents/{id} — phone, kidsCallMe, language (any of them)
  static Future<Me> updateMe({String? phone, String? kidsCallMe, String? language}) async => Me.fromJson(
    (await _call('PATCH', '/parents/$parentId', {
          'phone': ?phone,
          'kidsCallMe': ?kidsCallMe,
          'language': ?language,
        }))['data']
        as Map<String, dynamic>,
  );

  // ---- Parent PIN (P-06c) ----

  static Future<void> setPin(String pin) => _call('PATCH', '/parents/$parentId/pin', {'pin': pin});

  /// POST /parents/{id}/pin/reset — Forgot PIN: the new PIN with the account password, or a Google ID token.
  static Future<void> resetPin(String pin, {String? password, String? googleIdToken}) => _call(
    'POST',
    '/parents/$parentId/pin/reset',
    {'pin': pin, 'password': ?password, 'googleIdToken': ?googleIdToken},
  );

  /// DELETE /parents/{id} with the account password (or Google): the account, the children and their rules are
  /// deleted for good; the children's phones are let go at their next sync.
  static Future<void> deleteAccount({String? password, String? googleIdToken}) =>
      _call('DELETE', '/parents/$parentId', {'password': ?password, 'googleIdToken': ?googleIdToken});

  /// PATCH /parents/{id}/pin with the old PIN (P-28 Change PIN)
  static Future<void> changePin(String currentPin, String pin) =>
      _call('PATCH', '/parents/$parentId/pin', {'pin': pin, 'currentPin': currentPin});

  /// PATCH /parents/{id}/password (P-27). Other phones are logged out; this one keeps the new token.
  static Future<void> changePassword(String current, String next) async {
    final res = await _call('PATCH', '/parents/$parentId/password', {'currentPassword': current, 'newPassword': next});
    token = res['data']['token'] as String;
    await Store.set('token', token!);
  }

  /// POST /parents/{id}/password: an account made with Google adds a password (Google confirms it's them first).
  /// Other phones are logged out; this one keeps the new token.
  static Future<void> addPassword(String next, String googleIdToken) async {
    final res = await _call('POST', '/parents/$parentId/password', {
      'newPassword': next,
      'googleIdToken': googleIdToken,
    });
    token = res['data']['token'] as String;
    await Store.set('token', token!);
  }

  /// PATCH /parents/{id} name (the email and phone stay as they are)
  static Future<void> updateName(String name) => _call('PATCH', '/parents/$parentId', {'name': name});

  /// DELETE /children/{id} — the child, the phone link, rules and schedules
  static Future<void> deleteChild(String id) => _call('DELETE', '/children/$id');

  /// DELETE /devices/{id} — disconnect the child's phone (P-30)
  static Future<void> unpairDevice(String deviceId) => _call('DELETE', '/devices/$deviceId');

  // ---- Notifications (P-20 bell) ----

  /// The bell list, or with [deleted] the "Recently deleted" list (7 days).
  static Future<List<Notice>> notifications({bool deleted = false}) async => [
    for (final n in (await _call('GET', '/notifications${deleted ? '?deleted=true' : ''}'))['data'] as List)
      Notice.fromJson(n as Map<String, dynamic>),
  ];

  static Future<void> markRead(String id) => _call('PATCH', '/notifications/$id/read');
  static Future<void> markAllRead() => _call('POST', '/notifications/read-all');

  /// Swipe → "Recently deleted"; [forever] removes it now.
  static Future<void> deleteNotice(String id, {bool forever = false}) =>
      _call('DELETE', '/notifications/$id${forever ? '?forever=true' : ''}');
  static Future<void> restoreNotice(String id) => _call('POST', '/notifications/$id/restore');
  static Future<void> emptyDeleted() => _call('DELETE', '/notifications/deleted');

  // ---- Interests and rewards (P-07, P-09) ----

  /// GET /categories → (key, emoji, English, Arabic)
  static Future<List<(String, String, String, String)>> categories() async => [
    for (final c in (await _call('GET', '/categories'))['data'] as List)
      (c['key'] as String, c['emoji'] as String, c['nameEn'] as String, c['nameAr'] as String),
  ];

  /// GET /rewards → (id, title, emoji, points), oldest first
  static Future<List<(String, String, String, int)>> rewards() async => [
    for (final r in (await _call('GET', '/rewards'))['data'] as List)
      (r['id'] as String, r['title'] as String, r['emoji'] as String? ?? '🎁', r['points'] as int),
  ];

  /// POST /rewards → the new reward's id
  static Future<String> createReward(String title, String emoji, int points) async =>
      (await _call('POST', '/rewards', {'title': title, 'emoji': emoji, 'points': points}))['data']['id'] as String;

  static Future<void> updateReward(String id, String title, String emoji, int points) =>
      _call('PATCH', '/rewards/$id', {'title': title, 'emoji': emoji, 'points': points});

  static Future<void> deleteReward(String id) => _call('DELETE', '/rewards/$id');

  /// PUT /rewards — the whole shop in one request: [save] (with an id = change it, without = new) and the ids to
  /// [remove]. Returns the ids, in the order of [save].
  static Future<List<String>> saveRewards(List<Map<String, dynamic>> save, List<String> remove) async => [
    for (final id in (await _call('PUT', '/rewards', {'save': save, 'remove': remove}))['data']['ids'] as List)
      id as String,
  ];

  // ---- Schedules (P-17): Bedtime, School… ----

  static Future<List<Schedule>> schedules(String childId) async => [
    for (final x in (await _call('GET', '/children/$childId/schedules'))['data'] as List)
      Schedule.fromJson(x as Map<String, dynamic>),
  ];

  static Future<void> addSchedule(String childId, Schedule s) =>
      _call('POST', '/children/$childId/schedules', s.toJson());

  static Future<void> updateSchedule(String childId, String id, Map<String, dynamic> changes) =>
      _call('PATCH', '/children/$childId/schedules/$id', changes);

  static Future<void> deleteSchedule(String childId, String id) => _call('DELETE', '/children/$childId/schedules/$id');

  // ---- Home: screen time, lock, add time (P-13, P-16, P-16b) ----

  /// GET /children/{id}/usage → the last 7 days (oldest first) and the average (P-15 chart)
  static Future<UsageWeek> usageWeek(String childId) async =>
      UsageWeek.fromJson((await _call('GET', '/children/$childId/usage'))['data'] as Map<String, dynamic>);

  /// GET /home: the account, every child with his time and phone, and the bell's number, in one request.
  static Future<HomeData> home() async {
    final d = (await _call('GET', '/home'))['data'] as Map<String, dynamic>;
    final kids = (d['children'] as List).cast<Map<String, dynamic>>();
    final modes = await Future.wait([for (final k in kids) ChildModeStore.uses(k['id'] as String)]);
    return HomeData(Me.fromJson(d['me'] as Map<String, dynamic>), [
      for (final (i, k) in kids.indexed)
        (Child.fromJson(k), ScreenTime.fromJson(k['screenTime'] as Map<String, dynamic>), modes[i]),
    ], d['unread'] as int);
  }

  static Future<ScreenTime> screenTime(String childId) async =>
      ScreenTime.fromJson((await _call('GET', '/children/$childId/screen-time'))['data'] as Map<String, dynamic>);

  /// minutes: 30, 60 or null = until the parent unlocks. Lock, unlock and add time answer the new state.
  static Future<ScreenTime> lock(String childId, int? minutes) async => ScreenTime.fromJson(
    (await _call('POST', '/children/$childId/lock', {'minutes': minutes}))['data']['screenTime']
        as Map<String, dynamic>,
  );

  /// Open the phone during Bedtime (or another schedule): 15, 30 or 60 minutes, or null = until it ends
  static Future<ScreenTime> open(String childId, int? minutes) async => ScreenTime.fromJson(
    (await _call('POST', '/children/$childId/open', {'minutes': minutes}))['data'] as Map<String, dynamic>,
  );

  static Future<ScreenTime> unlock(String childId) async =>
      ScreenTime.fromJson((await _call('DELETE', '/children/$childId/lock'))['data'] as Map<String, dynamic>);

  /// 15, 30 or 60 more minutes for today
  static Future<ScreenTime> addTime(String childId, int minutes) async => ScreenTime.fromJson(
    (await _call('POST', '/children/$childId/bonus', {'minutes': minutes}))['data'] as Map<String, dynamic>,
  );

  // ---- Children (P-07, P-08, P-13) ----

  static Future<List<Child>> children() async => [
    for (final c in (await _call('GET', '/children'))['data'] as List) Child.fromJson(c as Map<String, dynamic>),
  ];

  static Future<Child> child(String id) async =>
      Child.fromJson((await _call('GET', '/children/$id'))['data'] as Map<String, dynamic>);

  static Future<Child> createChild(Map<String, dynamic> body) async =>
      Child.fromJson((await _call('POST', '/children', body))['data'] as Map<String, dynamic>);

  static Future<Child> updateChild(String id, Map<String, dynamic> body) async =>
      Child.fromJson((await _call('PATCH', '/children/$id', body))['data'] as Map<String, dynamic>);

  static Future<Rules> rules(String childId) async {
    final d = (await _call('GET', '/children/$childId/rules'))['data'] as Map<String, dynamic>;
    return Rules(d['schoolDayLimitMin'] as int, d['weekendLimitMin'] as int);
  }

  static Future<void> saveRules(String childId, int schoolDayMin, int weekendMin) =>
      _call('PUT', '/children/$childId/rules', {'schoolDayLimitMin': schoolDayMin, 'weekendLimitMin': weekendMin});

  // ---- Connect the child's phone (P-11) ----

  static Future<PairingCode> newCode(String childId) async {
    final d = (await _call('POST', '/children/$childId/pairing-code'))['data'] as Map<String, dynamic>;
    return PairingCode(d['code'] as String, d['qr'] as String, DateTime.parse(d['expiresAt'] as String).toLocal());
  }

  static Future<List<Device>> devices(String childId) async => [
    for (final d in (await _call('GET', '/children/$childId/devices'))['data'] as List)
      Device.fromJson(d as Map<String, dynamic>),
  ];

  // ---- The connection ----
  // Opening a secure connection costs more than the request itself (3 trips to the server before the first byte),
  // so one is opened early ([warmUp]) and kept for the next requests.

  static HttpClient _client = _newClient();
  static HttpClient _newClient() => HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..idleTimeout = const Duration(seconds: 60);

  static DateTime _lastUse = DateTime(2000);

  /// Opens the connection (and wakes the server and its database) before the button is pressed: called when a
  /// screen that will need the server opens, and while its form is being filled. Does nothing if one is still warm.
  static void warmUp() {
    if (!Server.online || DateTime.now().difference(_lastUse) < const Duration(seconds: 45)) return;
    _lastUse = DateTime.now();
    unawaited(_call('GET', '/health').then((_) {}, onError: (_) {}));
  }

  static AppLifecycleListener? _life;
  static DateTime? _leftAt;

  /// Back from the background: the network may have changed and the old connection may be dead without a word,
  /// so start a new one at once.
  static void watchResume() => _life ??= AppLifecycleListener(
    onHide: () => _leftAt = DateTime.now(),
    onShow: () {
      if (_leftAt == null || DateTime.now().difference(_leftAt!) < const Duration(seconds: 20)) return;
      _client.close(); // requests still running finish; the idle connections close
      _client = _newClient();
      _lastUse = DateTime(2000);
      warmUp();
    },
  );

  // ---- Child phone (C-01): join the parent with the 6-digit code ----

  /// PUT /child/character — the child picks his hero on his own phone (device token).
  /// POST /child/verify-pin — the Parent PIN typed on the child's phone (before Reset)
  static Future<void> childVerifyPin(String deviceToken, String pin) =>
      _call('POST', '/child/verify-pin', {'pin': pin}, deviceToken);

  /// POST /child/disconnect: the Parent PIN typed on the child's phone; the server disconnects this phone and
  /// tells the parent at once. A server without it yet (404) → only the PIN is checked, as before.
  static Future<void> childDisconnect(String deviceToken, String pin) async {
    try {
      await _call('POST', '/child/disconnect', {'pin': pin}, deviceToken);
    } on ApiError catch (e) {
      if (e.status != 404) rethrow;
      await childVerifyPin(deviceToken, pin);
    }
  }

  /// GET /child/rewards (the child's phone): the parent's rewards, cheapest first → (id, title, emoji, points)
  static Future<List<(String, String, String, int)>> childRewards(String deviceToken) async => [
    for (final r in (await _call('GET', '/child/rewards', null, deviceToken))['data']['rewards'] as List)
      (r['id'] as String, r['title'] as String, r['emoji'] as String? ?? '🎁', r['points'] as int),
  ];

  static Future<void> childPickHero(String deviceToken, String character) =>
      _call('PUT', '/child/character', {'character': character}, deviceToken);

  /// POST /child/connect { code, model, androidVersion } → this phone is the child's now.
  /// Then the lock module starts with the first policy (it asks GET /child/policy by itself from then on).
  static Future<ChildLink> childConnect(String code) async {
    final (model, androidVersion) = await PhoneInfo.get();
    final d =
        (await _call('POST', '/child/connect', {
              'code': code,
              'model': model,
              'androidVersion': androidVersion,
            }))['data']
            as Map<String, dynamic>;
    final link = ChildLink.fromServer(d);
    await link.save();
    await Guard.start(link.deviceToken, d['policy'] as Map<String, dynamic>?);
    return link;
  }

  static Future<Map<String, dynamic>> _call(
    String method,
    String path, [
    Map<String, dynamic>? body,
    String? bearer,
  ]) async {
    _lastUse = DateTime.now();
    try {
      return await _send(method, path, body, bearer);
    } on ApiError {
      rethrow;
    } catch (e) {
      // the server closed a kept connection at the same moment: a GET changes nothing, so ask once more
      if (method == 'GET' && e is HttpException) {
        try {
          return await _send(method, path, body, bearer);
        } on ApiError {
          rethrow;
        } catch (_) {}
      }
      throw ApiError(0, 'NETWORK', tr('No connection', 'مفيش اتصال'));
    }
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? bearer,
  ) async {
    final req = await _client.openUrl(method, Uri.parse('$apiUrl$path'));
    final auth = bearer ?? token; // the child phone sends its device token instead
    if (auth != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $auth');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    // online: the free server sleeps after 15 idle minutes and takes about 50 s to wake up
    final res = await req.close().timeout(Duration(seconds: Server.online ? 70 : 15));
    final text = await res.transform(utf8.decoder).join();
    final json = text.isEmpty ? <String, dynamic>{} : jsonDecode(text) as Map<String, dynamic>;
    if (res.statusCode >= 200 && res.statusCode < 300) return json;
    final err = json['error'] as Map<String, dynamic>?;
    throw ApiError(
      res.statusCode,
      err?['code'] as String? ?? 'HTTP_${res.statusCode}',
      err?['message'] as String? ?? json['message'] as String? ?? tr('Something went wrong', 'حصلت مشكلة'),
      err?['details'] is Map<String, dynamic> ? err!['details'] as Map<String, dynamic> : const {},
    );
  }
}
