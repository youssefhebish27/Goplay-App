import 'package:material_ui/material_ui.dart';

import 'guard.dart';
import 'pairing_api.dart';
import 'protect_screen.dart';
import 'theme.dart';
import 'welcome_screen.dart';

/// C-01s "Hi Adam!" — the phone is connected. In this module it stops here: no Continue.
/// The 🛡️ at the top opens C-02 "Protect this phone" (the lock module's permissions) and comes back here.
class HiScreen extends StatefulWidget {
  final Pairing pairing;
  const HiScreen(this.pairing, {super.key});

  @override
  State<HiScreen> createState() => _HiScreenState();
}

class _HiScreenState extends State<HiScreen> with WidgetsBindingObserver {
  int left = requiredPerms.length; // required permissions still off

  Pairing get pairing => widget.pairing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final s = await Guard.permissions();
    final l = requiredPerms.where((p) => s[p.key] != true).length;
    if (mounted && l != left) setState(() => left = l);
  }

  Future<void> _protect(BuildContext context) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProtectScreen(pairing)));
    _check();
  }

  /// Test button (top "<"): stop the lock, forget the pairing and go back to Welcome, to try again.
  /// In the real app only the parent can unpair (C-01b).
  Future<void> _backToWelcome(BuildContext context) async {
    await Guard.stop();
    await Store.clear();
    if (!context.mounted) return;
    await Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final p = pairing;
    return PopScope(
      canPop: false, // Android Back does nothing: the phone is already connected
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(children: [
                  BackSquareButton(onTap: () => _backToWelcome(context)),
                  const Spacer(),
                  _ShieldButton(left: left, onTap: () => _protect(context)),
                ]),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(children: [
                    const Spacer(flex: 2),
                    // the child's own character (the whole picture, nothing cut)
                    Image.asset(
                      'assets/characters/${p.character}.png',
                      width: 210,
                      height: 210,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => Image.asset('assets/characters/k1_boy_yellow.png', width: 210, height: 210),
                    ),
                    const SizedBox(height: 26),
                    Text('Hi ${p.childName}! 👋',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: navy)),
                    const SizedBox(height: 8),
                    Text("This phone is now connected to ${p.kidsCallMe}'s GoPlay.",
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: grey)),
                    const SizedBox(height: 26),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF6FF),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFCFE3FA), width: 1.5),
                      ),
                      child: const Row(children: [
                        Text('🛡️', style: TextStyle(fontSize: 26)),
                        SizedBox(width: 12),
                        Expanded(
                          child: Text('Next, Mum or Dad sets up protection with you. It takes 2 minutes.',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: navy, height: 1.35)),
                        ),
                      ]),
                    ),
                    const Spacer(flex: 3),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The 🛡️ at the top right: a red number = permissions still off, a green tick = protected.
class _ShieldButton extends StatelessWidget {
  final int left;
  final VoidCallback onTap;
  const _ShieldButton({required this.left, required this.onTap});

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        Material(
          color: Colors.white,
          elevation: 1,
          shadowColor: const Color(0x22000000),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: const SizedBox(width: 48, height: 48, child: Center(child: Text('🛡️', style: TextStyle(fontSize: 24)))),
          ),
        ),
        Positioned(
          right: -5,
          top: -5,
          child: IgnorePointer(
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: left == 0 ? const Color(0xFF22B45E) : red,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: left == 0
                  ? const Icon(Icons.check, size: 12, color: Colors.white)
                  : Text('$left', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Colors.white)),
            ),
          ),
        ),
      ]);
}
