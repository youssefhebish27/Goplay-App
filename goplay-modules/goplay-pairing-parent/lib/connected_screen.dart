import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'reset.dart';
import 'screen_time_screen.dart';
import 'theme.dart';

/// P-11b "Adam's phone is connected!" with the phone's model · Android version.
/// In this module the bottom button is "Continue" → P-15 Adam's screen time.
class ConnectedScreen extends StatelessWidget {
  final Child child;
  final Device device;
  const ConnectedScreen(this.child, this.device, {super.key});

  @override
  Widget build(BuildContext context) {
    final name = child.name;
    return ResetOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: Column(
              children: [
                TopBar('Connect $name', onBack: () => resetToWelcome(context)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: Container(
                                height: 5,
                                decoration: BoxDecoration(color: blue, borderRadius: BorderRadius.circular(3)),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Step 4 of 4',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: grey),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                    child: Column(
                      children: [
                        const _SuccessIcon(),
                        const SizedBox(height: 18),
                        Text(
                          "$name's phone is connected!",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "Now finish the protection setup on $name's phone.",
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 14.5, color: grey),
                        ),
                        const SizedBox(height: 18),
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 10, offset: Offset(0, 3))],
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEAF3FC),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.phone_android, color: navy),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "$name's phone",
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(device.details, style: const TextStyle(fontSize: 13, color: grey)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Chip2('● Connected', color: green, background: greenBg, small: true),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(18)),
                          child: Row(
                            children: [
                              const Text('👉', style: TextStyle(fontSize: 22)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  "Keep $name's phone with you — next you give it the permissions.",
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: amberText,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: BigButton(
                    'Continue',
                    onTap: () =>
                        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ScreenTimeScreen(child))),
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

/// The light-blue rounded square with the green tick and two little sparkles.
class _SuccessIcon extends StatelessWidget {
  const _SuccessIcon();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 104,
    height: 104,
    child: Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFD9ECFA),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: navy, width: 3.5),
          ),
        ),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xFF22B45E),
              shape: BoxShape.circle,
              border: Border.all(color: navy, width: 3),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 38),
          ),
        ),
        const Positioned(
          right: 16,
          top: 12,
          child: Text('✦', style: TextStyle(fontSize: 18, color: Color(0xFFF2A922))),
        ),
        const Positioned(
          left: 16,
          bottom: 16,
          child: Text('✦', style: TextStyle(fontSize: 12, color: Color(0xFFF2A922))),
        ),
      ],
    ),
  );
}
