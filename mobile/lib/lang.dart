// English / Arabic. The language is picked on S-02 (or in Settings) and saved on the phone.
// Every text on screen is written as tr('English', 'عربي'). Arabic turns the whole app right-to-left.
import 'package:goplay_lock/goplay_lock.dart';
import 'package:material_ui/material_ui.dart';

import 'store.dart';

class Lang {
  static final notifier = ValueNotifier<String>('en');
  static bool get ar => notifier.value == 'ar';
  static String get code => notifier.value;

  /// The saved language (the app's start). Nothing saved yet: the phone's own language.
  static Future<void> load() async {
    final saved = await Store.get('lang');
    final phone = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    notifier.value = saved ?? (phone == 'ar' ? 'ar' : 'en');
    _tellLock();
  }

  /// Change the language now: the whole app redraws at once, and it is remembered.
  static Future<void> set(String code) async {
    notifier.value = code;
    await Store.set('lang', code);
    _tellLock();
  }

  /// The lock screen and the time warnings run outside the app: the lock module keeps a copy.
  static void _tellLock() => GoplayLock.setLanguage(notifier.value).catchError((_) {});
}

String tr(String en, String ar) => Lang.ar ? ar : en;

/// A length of time, short: "2h 40m" / "45m" / "3h" — Arabic "2 س 40 د" / "45 د" / "3 س".
String hm(int min) {
  final h = min ~/ 60, m = min % 60;
  if (Lang.ar) return h == 0 ? '$m د' : (m == 0 ? '$h س' : '$h س $m د');
  if (h == 0) return '${m}m';
  return m == 0 ? '${h}h' : '${h}h ${m}m';
}

/// A length of time in words, for the child: "3 hours" / "45 minutes" — Arabic "3 ساعات" / "ساعتين و20 دقيقة".
String hoursWords(int min) {
  final h = min ~/ 60, m = min % 60;
  if (Lang.ar) {
    final hours = switch (h) {
      0 => '',
      1 => 'ساعة',
      2 => 'ساعتين',
      <= 10 => '$h ساعات',
      _ => '$h ساعة',
    };
    final mins = m == 0 ? '' : '$m دقيقة';
    return [hours, mins].where((x) => x.isNotEmpty).join(' و');
  }
  if (m == 0) return '$h hour${h == 1 ? '' : 's'}';
  if (h == 0) return '$m minutes';
  return '${h}h ${m}m';
}

/// A time of day: "21:00" → "9:00 PM" — Arabic "9:00 م" (ص = morning, م = evening).
String clockTime(Object? t) {
  final p = '$t'.split(':');
  if (p.length < 2) return '$t';
  final h = int.tryParse(p[0]) ?? 0;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return Lang.ar ? '$h12:${p[1]} ${h < 12 ? 'ص' : 'م'}' : '$h12:${p[1]} ${h < 12 ? 'AM' : 'PM'}';
}
