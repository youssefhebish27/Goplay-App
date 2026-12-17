import 'package:flutter/services.dart';

/// The only thing the GoPlay app sees of the lock module.
/// Names are the contract with Flutter (09 · Lock Team Guide, chapter 6).
class GoplayLock {
  static const _m = MethodChannel('goplay/lock');
  static const _e = EventChannel('goplay/lock/events');

  /// The permissions (accessibility, usage, overlay, battery, notifications) + `running`.
  static Future<Map<String, bool>> status() async =>
      Map<String, bool>.from(await _m.invokeMethod('getStatus'));

  /// Opens the right Android settings page: accessibility | usage | overlay | battery | notifications.
  static Future<void> openSettings(String type) =>
      _m.invokeMethod('openSettings', {'type': type});

  /// Saves the session and starts the guard.
  static Future<void> start({required String deviceToken, required String apiUrl}) =>
      _m.invokeMethod('start', {'deviceToken': deviceToken, 'apiUrl': apiUrl});

  /// Saves a policy (the JSON of GET /child/policy → data) and decides again now.
  static Future<void> savePolicy(String json) =>
      _m.invokeMethod('savePolicy', {'json': json});

  /// Fetches the policy from the server now (after a POLICY_CHANGED push).
  static Future<void> syncNow() => _m.invokeMethod('syncNow');

  /// The app's language ('en' / 'ar'), kept by the lock module for the lock screen and the time warnings.
  static Future<void> setLanguage(String code) => _m.invokeMethod('setLanguage', {'code': code});
  static Future<String> language() async => await _m.invokeMethod<String>('language') ?? 'en';

  /// {state: OPEN|TIME_UP|SCHEDULE|MANUAL, minutesLeft, until, name, usedMin, childName, ...}
  static Future<Map<String, dynamic>> state() async =>
      Map<String, dynamic>.from(await _m.invokeMethod('getState'));

  /// From the lock screen: opens the normal GoPlay app (optionally on a route, e.g. a mission).
  static Future<void> openApp([String? route]) => _m.invokeMethod('openApp', {'route': route});

  /// After Lock now inside GoPlay: leave GoPlay so the lock screen goes up at once.
  static Future<void> showLock() => _m.invokeMethod('showLock');

  /// Opens the phone app (Call Mum / Emergency).
  static Future<void> dial([String? number]) =>
      _m.invokeMethod('dial', {'number': number});

  /// Stops everything and clears the saved data (unpair).
  static Future<void> stop() => _m.invokeMethod('stop');

  /// Live updates: {type: "state", state, minutesLeft, usedMin, ...}
  static Stream<Map<dynamic, dynamic>> events() =>
      _e.receiveBroadcastStream().cast<Map<dynamic, dynamic>>();

  // ---- testing only (the spike's example app) ----
  static Future<Map<String, dynamic>> debugInfo() async =>
      Map<String, dynamic>.from(await _m.invokeMethod('debugInfo'));
  static Future<void> resetUsage() => _m.invokeMethod('resetUsage');

  /// Turns off what the app can turn off by itself (accessibility, device admin) and stops the guard.
  static Future<void> resetPermissions() => _m.invokeMethod('resetPermissions');
}
