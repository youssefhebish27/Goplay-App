// Google log in (P-01, P-02): Google's own account picker gives an ID token,
// the server checks it with Google and answers with our token, like a normal log in.
import 'package:google_sign_in/google_sign_in.dart';
import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'setup.dart';
import 'theme.dart';
import 'lang.dart';

/// The Web OAuth client id (Google Cloud project goplay-kids-2026). It is not a secret:
/// it tells Google which server the ID token is for, and the server only accepts tokens made for it.
const googleServerClientId = '764929137270-h3pmq19mnkjar2eb2vse9409d1mlih4j.apps.googleusercontent.com';

class GoogleAuth {
  static Future<void>? _ready;

  static Future<void> _init() => _ready ??= GoogleSignIn.instance.initialize(serverClientId: googleServerClientId);

  /// Opens Google's account picker. Returns the ID token, or null when the parent closed the picker.
  static Future<String?> idToken() async {
    await _init();
    try {
      final account = await GoogleSignIn.instance.authenticate();
      return account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      debugPrint('[google] ${e.code.name}: ${e.description}'); // shows in the phone log (adb logcat)
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      rethrow;
    }
  }

  /// On log out: the next Google log in asks which account again.
  static Future<void> signOut() async {
    try {
      await _init();
      await GoogleSignIn.instance.signOut();
    } catch (_) {} // never signed in with Google, or no Google services: nothing to do
  }
}

/// "G  Continue with Google": logs in (or makes the account the first time) and opens the next setup step.
class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key});

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  bool busy = false;

  Future<void> _go() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final token = await GoogleAuth.idToken();
      if (token == null) return; // the parent closed Google's window
      await Api.google(token);
      final me = await Api.me();
      Setup.reset();
      if (mounted) await openStep(context, me);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true);
    } on GoogleSignInException catch (_) {
      if (mounted) {
        toast(
          context,
          tr(
            'Google log in did not work. Try again, or use your email.',
            'الدخول بجوجل منفعش. جرّب تاني، أو ادخل بالإيميل.',
          ),
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 56,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: navy,
        side: const BorderSide(color: line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: busy ? null : _go,
      child: busy
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ShaderMask(
                  blendMode: BlendMode.srcIn,
                  shaderCallback: (r) => const SweepGradient(
                    colors: [
                      Color(0xFF4285F4),
                      Color(0xFF34A853),
                      Color(0xFFFBBC05),
                      Color(0xFFEA4335),
                      Color(0xFF4285F4),
                    ],
                  ).createShader(r),
                  child: const Text('G', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 10),
                Text(
                  tr('Continue with Google', 'كمّل بجوجل'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ],
            ),
    ),
  );
}
