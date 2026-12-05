import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'connect_screen.dart';
import 'screen_time_screen.dart';
import 'theme.dart';

/// S-06 "Welcome to GoPlay!" — parent phone or child phone?
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool busy = false;

  /// I'm a Parent: log in (test account) → Adam has no phone yet → P-11 Connect, else → P-15 Screen time.
  Future<void> _parent() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final child = await Api.start();
      final devices = await Api.devices();
      if (!mounted) return;
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => devices.isEmpty ? ConnectScreen(child) : ScreenTimeScreen(child)));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Image.asset('assets/logo.png', width: 150, cacheWidth: 360),
                const SizedBox(height: 24),
                const Text(
                  'Welcome to GoPlay!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: navy),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose how you want to start your adventure.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: grey),
                ),
                const SizedBox(height: 28),
                _RoleCard(
                  picture: 'assets/role_parent.png',
                  title: "I'm a Parent",
                  sub: 'Screen time, missions and rewards.',
                  busy: busy,
                  onTap: _parent,
                ),
                const SizedBox(height: 14),
                _RoleCard(
                  picture: 'assets/role_child.png',
                  title: "I'm a Child",
                  sub: 'Connect this phone to your parent.',
                  onTap: () => toast(context, "This is the parent app. Use GoPlay_Pairing_Module_Child on Adam's phone."),
                ),
                const Spacer(flex: 3),
                const Text(
                  'Already have a parent account?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: grey),
                ),
                TextButton(
                  onPressed: _parent,
                  child: const Text(
                    'Log In',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: blue),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final String picture, title, sub;
  final VoidCallback onTap;
  final bool busy;
  const _RoleCard({required this.picture, required this.title, required this.sub, required this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 2,
    shadowColor: const Color(0x22000000),
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Image.asset(picture, width: 58, height: 58, cacheWidth: 168),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: navy),
                  ),
                  const SizedBox(height: 2),
                  Text(sub, style: const TextStyle(fontSize: 13, color: grey)),
                ],
              ),
            ),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Color(0xFFF1F3F7), shape: BoxShape.circle),
              child: busy
                  ? const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Icon(Icons.chevron_right, color: navy),
            ),
          ],
        ),
      ),
    ),
  );
}
