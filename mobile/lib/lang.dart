// English / Arabic. The language is picked on S-02 and saved on the phone.
// Every text on screen is written as tr('English', 'عربي').
import 'package:material_ui/material_ui.dart';

class Lang {
  static final notifier = ValueNotifier<String>('en');
  static bool get ar => notifier.value == 'ar';
  static String get code => notifier.value;
}

String tr(String en, String ar) => Lang.ar ? ar : en;
