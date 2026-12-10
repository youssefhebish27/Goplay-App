// What the parent fills in during the first setup, and where the app opens (S-01 rules).
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'lang.dart';
import 'screens/add_child_screen.dart';
import 'screens/connect_screen.dart';
import 'screens/home_screen.dart';
import 'screens/pin_screens.dart';
import 'screens/reward_screen.dart';
import 'screens/rules_screen.dart';
import 'store.dart';
import 'widgets.dart';

/// The 6 characters (3 boys, 3 girls).
const characters = ['k1_boy_yellow', 'k2_boy_green', 'k3_boy_red', 'k4_girl_pink', 'k5_girl_yellow', 'k6_girl_purple'];

String characterAsset(String key) => 'assets/characters/$key.png';

/// The 10 interests: key saved on the server → (emoji, English, Arabic).
const interests = {
  'drawing': ('🎨', 'Drawing', 'رسم'),
  'building': ('🧱', 'Building', 'بناء'),
  'cleaning': ('🧹', 'Cleaning', 'تنضيف'),
  'crafts': ('✂️', 'Crafts', 'أشغال'),
  'reading': ('📚', 'Reading', 'قراءة'),
  'writing': ('✏️', 'Writing', 'كتابة'),
  'kitchen': ('🍳', 'Kitchen', 'مطبخ'),
  'plants': ('🌱', 'Plants', 'نباتات'),
  'puzzles': ('🧩', 'Puzzles', 'ألغاز'),
  'study': ('🎒', 'Study', 'مذاكرة'),
};

const ageGroups = {'A6_7': '6–7', 'A8_9': '8–9', 'A10_11': '10–11', 'A12_13': '12–13'};

/// "Adam calls you" choices for each language.
List<String> get callNames => Lang.ar ? ['ماما', 'بابا', 'مامي', 'بابي'] : ['Mum', 'Dad', 'Mama', 'Baba'];

/// The first child while the parent sets him up (kept when going back from P-08 to P-07).
class ChildDraft {
  String? childId; // set once the child is saved on the server
  String? character;
  String name = '';
  String? ageGroup;
  final Set<String> interests = {};
  String? kidsCallMe;
  int schoolDayMin = 180;
  int weekendMin = 240;
  bool weekendDifferent = false;
  final List<RewardItem> rewards = starterRewards(); // P-09, kept on the phone for now
}

class Setup {
  static ChildDraft draft = ChildDraft();
  static String parentName = '';

  static void reset() {
    draft = ChildDraft();
    parentName = '';
  }
}

/// After log in / on every launch: open the step the parent stopped at.
/// PIN → P-06 · CHILD → P-07 · RULES → P-08 · CONNECT → P-11 · DONE → P-13.
Future<void> openStep(BuildContext context, Me me) async {
  Setup.parentName = me.name;
  final d = Setup.draft;
  d.kidsCallMe ??= me.kidsCallMe;
  Widget screen;
  switch (me.step) {
    case 'PIN':
      screen = const CreatePinScreen();
    case 'CHILD':
      screen = const AddChildScreen();
    case 'CONNECT' when await ChildModeStore.uses(me.setupChildId!): // the child uses this phone → setup is finished
      screen = const HomeScreen();
    case 'RULES' || 'CONNECT':
      // Fill the draft from the server, so Back to P-07 / P-08 shows what was saved
      final child = await Api.child(me.setupChildId!);
      final rules = await Api.rules(child.id);
      d
        ..childId = child.id
        ..character = child.character
        ..name = child.name
        ..ageGroup = child.ageGroup
        ..schoolDayMin = rules.schoolDayLimitMin
        ..weekendMin = rules.weekendLimitMin
        ..weekendDifferent = rules.schoolDayLimitMin != rules.weekendLimitMin;
      d.interests
        ..clear()
        ..addAll(child.interests);
      screen = me.step == 'RULES' ? const RulesScreen() : ConnectScreen(child);
    default:
      screen = const HomeScreen();
  }
  if (context.mounted) goTo(context, screen);
}
