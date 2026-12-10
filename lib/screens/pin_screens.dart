// F2 part 2: P-06 Create your Parent PIN → P-06c Confirm your PIN → P-06s PIN created.
// Weak PIN (1111, 1234 …) or two different PINs = P-06x: red dots for 1 s, then the dots clear and he
// tries again on the SAME page (a wrong confirm stays on P-06c, it does not go back to P-06).
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../lang.dart';
import '../theme.dart';
import '../widgets.dart';
import 'add_child_screen.dart';
import 'create_account_screen.dart';

/// Same rule as the server: all the same digit, or a straight run up or down.
bool isWeakPin(String pin) {
  final d = pin.split('').map(int.parse).toList();
  if (d.every((x) => x == d[0])) return true;
  var up = true, down = true;
  for (var i = 1; i < d.length; i++) {
    if (d[i] != d[i - 1] + 1) up = false;
    if (d[i] != d[i - 1] - 1) down = false;
  }
  return up || down;
}

/// P-06 (and P-06c when [first] is given).
class CreatePinScreen extends StatefulWidget {
  final String? first; // the PIN typed on P-06; null = this is P-06
  final String? message; // red line shown when we come back after a mistake
  const CreatePinScreen({super.key, this.message}) : first = null;
  const CreatePinScreen.confirm(String this.first, {super.key}) : message = null;

  bool get confirming => first != null;

  @override
  State<CreatePinScreen> createState() => _CreatePinScreenState();
}

class _CreatePinScreenState extends State<CreatePinScreen> {
  String pin = '';
  bool wrong = false, busy = false;
  late String? message = widget.message;

  void _digit(String d) {
    if (pin.length >= 4 || wrong || busy) return;
    setState(() {
      pin += d;
      message = null;
    });
    if (pin.length == 4) _full();
  }

  void _delete() {
    if (pin.isEmpty || wrong || busy) return;
    setState(() => pin = pin.substring(0, pin.length - 1));
  }

  /// Red dots for 1 s, then [then].
  void _fail(String text, VoidCallback then) {
    setState(() {
      wrong = true;
      message = text;
    });
    Timer(const Duration(seconds: 1), () {
      if (mounted) then();
    });
  }

  Future<void> _full() async {
    if (!widget.confirming) {
      if (isWeakPin(pin)) {
        return _fail(
          tr('Choose a PIN that is harder to guess', 'اختار رقم صعب حد يخمّنه'),
          () => setState(() {
            wrong = false;
            pin = '';
          }),
        );
      }
      goTo(context, CreatePinScreen.confirm(pin));
      return;
    }
    if (pin != widget.first) {
      return _fail(
        tr("The PINs don't match. Type it again.", 'الرقمين مش زي بعض. اكتبه تاني.'),
        () => setState(() {
          wrong = false;
          pin = '';
        }),
      );
    }
    setState(() => busy = true);
    try {
      await Api.setPin(pin);
      if (mounted) goTo(context, const PinReadyScreen());
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'WEAK_PIN') {
        goTo(context, CreatePinScreen(message: tr('Choose a PIN that is harder to guess', 'اختار رقم صعب حد يخمّنه')));
      } else if (e.code == 'PIN_EXISTS') {
        goTo(context, const PinReadyScreen()); // already saved (e.g. the answer was lost on the way)
      } else {
        toast(context, e.friendly, error: true);
        setState(() {
          busy = false;
          pin = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirming = widget.confirming;
    final wide = isWide(context);
    final back = Align(
      alignment: AlignmentDirectional.centerStart,
      child: BackSquareButton(
        // P-06 Back → P-02s (the account is already made) · P-06c Back → P-06
        onTap: () => goTo(context, confirming ? const CreatePinScreen() : const AccountCreatedScreen()),
      ),
    );
    final header = <Widget>[
      const Sticker('assets/icons/ic_lock.png', size: 92),
      const SizedBox(height: 14),
      Text(
        confirming ? tr('Confirm your PIN', 'أكّد الرقم السري') : tr('Create your Parent PIN', 'اعمل الرقم السري'),
        textAlign: TextAlign.center, // both pages look the same, so nothing jumps
        style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: navy),
      ),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          confirming
              ? tr('Type the same 4 digits again.', 'اكتب نفس الـ 4 أرقام تاني.')
              : tr(
                  "4 digits only you know. You'll type it on your child's phone, so they can't remove GoPlay or leave Child Mode.",
                  '4 أرقام إنت بس اللي تعرفهم. هتكتبهم على موبايل طفلك، عشان ميقدرش يمسح GoPlay أو يخرج من وضع الطفل.',
                ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, color: grey, height: 1.35),
        ),
      ),
      const SizedBox(height: 22),
      PinDots(pin.length, wrong: wrong),
      SizedBox(
        height: 34,
        child: Center(
          child: busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
              : message == null
              ? null
              : Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: red, fontWeight: FontWeight.w700),
                ),
        ),
      ),
    ];
    final pad = PinPad(onDigit: _digit, onDelete: _delete);
    return CloseAppOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            maxWidth: wide ? 1000 : 560,
            child: FillScroll(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: wide
                  // tablet sideways: the words on the left, the number pad on the right
                  ? Column(
                      children: [
                        back,
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: header),
                              ),
                              Expanded(child: Center(child: pad)),
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        back,
                        const Spacer(),
                        ...header,
                        const SizedBox(height: 18),
                        pad,
                        const Spacer(flex: 2),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// P-06s "Your PIN is ready!" → Add your child.
class PinReadyScreen extends StatelessWidget {
  const PinReadyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uses = [
      tr('Remove GoPlay from your child\'s phone', 'يمسح GoPlay من موبايل طفلك'),
      tr("Change GoPlay's settings there", 'يغيّر إعدادات GoPlay هناك'),
      tr('Leave Child Mode on your phone', 'يخرج من وضع الطفل على موبايلك'),
    ];
    return CloseAppOnBack(
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            child: FillScroll(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                children: [
                  const Spacer(),
                  const Sticker('assets/icons/ic_lock.png', size: 120),
                  const SizedBox(height: 16),
                  Text(
                    tr('Your PIN is ready!', 'الرقم السري جاهز!'),
                    style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w900, color: navy),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr(
                      "It's yours, not your child's. GoPlay asks for it before anyone can:",
                      'ده بتاعك إنت، مش بتاع طفلك. GoPlay بيطلبه قبل ما أي حد:',
                    ),
                    style: const TextStyle(fontSize: 15, color: grey),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: greenBg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFBDE8D2)),
                    ),
                    child: Column(
                      children: [
                        for (final u in uses)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                const Icon(Icons.check, color: green, size: 22),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    u,
                                    style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(18)),
                    child: Row(
                      children: [
                        const Text('🤫', style: TextStyle(fontSize: 22)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr("Keep it secret — don't tell your kids.", 'خلّيه سر — متقولوش للولاد.'),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: amberText),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                  BigButton(tr('Add your child', 'ضيف طفلك'), onTap: () => goTo(context, const AddChildScreen())),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
