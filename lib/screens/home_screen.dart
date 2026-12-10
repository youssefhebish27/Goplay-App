// P-13 Parent Home (simple test version): "Good evening, Mariam" + a card for each child
// from the database with his character and whether his phone is connected.
// Test build: Home only (no Settings tab); every app launch starts the journey again.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../lang.dart';
import '../setup.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'child_mode_screens.dart';

class _Kid {
  final Child child;
  final Device? device;
  final bool childMode; // uses this phone (P-12)
  _Kid(this.child, this.device, this.childMode);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Me? me;
  List<_Kid>? kids;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => error = null);
    try {
      final m = await Api.me();
      final children = await Api.children();
      final list = [
        for (final c in children) _Kid(c, (await Api.devices(c.id)).firstOrNull, await ChildModeStore.uses(c.id)),
      ];
      if (mounted) {
        setState(() {
          me = m;
          kids = list;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.friendly);
    }
  }

  String get _hello {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Good morning,', 'صباح الخير،');
    if (h < 17) return tr('Good afternoon,', 'مساء الخير،');
    return tr('Good evening,', 'مساء الخير،');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: PhoneWidth(child: _home())),
  );

  Widget _home() {
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: red, fontSize: 15),
              ),
              const SizedBox(height: 14),
              BigButton(tr('Try again', 'جرّب تاني'), onTap: _load),
            ],
          ),
        ),
      );
    }
    if (kids == null) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hello,
                      style: const TextStyle(fontSize: 14, color: grey, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${me!.name.split(' ').first} 👋',
                      style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ],
                ),
              ),
              Material(
                color: Colors.white,
                shape: const CircleBorder(),
                child: IconButton(
                  onPressed: () => toast(context, tr('Notifications come later.', 'الإشعارات جاية بعدين.')),
                  icon: const Icon(Icons.notifications_none, color: navy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (kids!.isEmpty)
            Text(tr('No children yet.', 'مفيش أطفال لسه.'), style: const TextStyle(color: grey, fontSize: 15)),
          for (final k in kids!) _ChildCard(k, me!.kidsCallMe ?? callNames.first),
        ],
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  final _Kid kid;
  final String callMe;
  const _ChildCard(this.kid, this.callMe);

  @override
  Widget build(BuildContext context) {
    final c = kid.child, d = kid.device;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 12, offset: Offset(0, 3))],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: const Color(0xFFEAF3FC),
            backgroundImage: ResizeImage(AssetImage(characterAsset(c.character)), width: 200),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.name,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: navy),
                ),
                const SizedBox(height: 4),
                d == null
                    ? Chip2(
                        kid.childMode ? 'Child Mode only' : tr('Not connected', 'مش متربط'),
                        color: kid.childMode ? const Color(0xFF1B5FA8) : grey,
                        background: kid.childMode ? const Color(0xFFE3F0FD) : const Color(0xFFEDEFF3),
                        small: true,
                      )
                    : Chip2(tr('● Connected', '● متربط'), color: green, background: greenBg, small: true),
                if (d != null) ...[
                  const SizedBox(height: 4),
                  Text(d.details, style: const TextStyle(fontSize: 12.5, color: grey)),
                ],
              ],
            ),
          ),
          // the child uses this phone → hand it over again (leaving needs the Parent PIN, C-20)
          if (kid.childMode && d == null)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFFFB627),
                foregroundColor: navy,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () =>
                  goTo(context, ChildModeHubScreen(ChildModeKid(name: c.name, character: c.character, callMe: callMe))),
              child: const Text('Child Mode 🚀', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
            ),
        ],
      ),
    );
  }
}
