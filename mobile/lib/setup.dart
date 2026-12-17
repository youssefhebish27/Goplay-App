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

/// Each hero's name and colour, shown when the child picks (English, Arabic, colour).
const heroes = {
  'k1_boy_yellow': ('Sunny', 'صني', Color(0xFFFFC83D)),
  'k2_boy_green': ('Leo', 'ليو', Color(0xFF3CC98B)),
  'k3_boy_red': ('Max', 'ماكس', Color(0xFFFF6B5E)),
  'k4_girl_pink': ('Rosy', 'روزي', Color(0xFFFF8CC6)),
  'k5_girl_yellow': ('Goldie', 'جولدي', Color(0xFFFFB627)),
  'k6_girl_purple': ('Luna', 'لونا', Color(0xFF9B7BFF)),
};

/// The interests: key saved on the server → (emoji, English, Arabic).
/// Starts with the built-in 10; loadInterests() replaces them with the server's categories.
var interests = <String, (String, String, String)>{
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

/// GET /categories → the interests list (kept as it is if the server can't be reached).
Future<void> loadInterests() async {
  try {
    final list = await Api.categories();
    if (list.isNotEmpty) interests = {for (final c in list) c.$1: (c.$2, c.$3, c.$4)};
  } on ApiError {
    // keep the built-in list
  }
}

const ageGroups = {'A6_7': '6–7', 'A8_9': '8–9', 'A10_11': '10–11', 'A12_13': '12–13'};

/// "Adam calls you" choices for each language.
List<String> get callNames => Lang.ar ? ['ماما', 'بابا', 'مامي', 'بابي'] : ['Mum', 'Dad', 'Mama', 'Baba'];

/// The first child while the parent sets him up (kept when going back from P-08 to P-07).
class ChildDraft {
  String? childId; // set once the child is saved on the server
  bool fromHome = false; // opened with + on Home: ✕ and Back lead to Home (setup_exit.dart)
  String name = ''; // the child picks the character himself (hero_screen.dart)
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

  /// The pairing code for the Connect screen, asked one screen earlier so the QR shows at once.
  static (String childId, Future<PairingCode> code)? _code;
  static void askCode(String childId) {
    final code = Api.newCode(childId);
    code.ignore(); // an error is shown by the Connect screen, if it is still there
    _code = (childId, code);
  }

  /// The code asked before (once, and only with 3 minutes or more left), or a new one.
  static Future<PairingCode> code(String childId) async {
    final ready = _code;
    _code = null;
    if (ready != null && ready.$1 == childId) {
      try {
        final c = await ready.$2;
        if (c.expiresAt.difference(DateTime.now()).inMinutes >= 3) return c;
      } on ApiError {
        // ask again below
      }
    }
    return Api.newCode(childId);
  }

  static void reset() {
    _code = null;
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
