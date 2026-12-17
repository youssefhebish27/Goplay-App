// Settings → Your account → Delete my account: says what goes, then the account password
// (or Google, for an account made with Google) before DELETE /parents/{id}. Cannot be undone.
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../google_auth.dart';
import '../lang.dart';
import '../store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'start_screens.dart';

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final password = TextEditingController();
  Me? me;
  String? error;
  bool busy = false, show = false;

  @override
  void initState() {
    super.initState();
    Api.me().then((m) => mounted ? setState(() => me = m) : null).catchError((Object e) {
      if (mounted) {
        setState(
          () => error = e is ApiError ? e.friendly : tr('Something went wrong. Try again.', 'حصلت مشكلة. جرّب تاني.'),
        );
      }
    });
  }

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> _delete({String? googleToken}) async {
    if (googleToken == null && password.text.isEmpty) {
      return setState(() => error = tr('Type your account password', 'اكتب كلمة سر الحساب'));
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await Api.deleteAccount(password: googleToken == null ? password.text : null, googleIdToken: googleToken);
      await Api.logout();
      await GoogleAuth.signOut();
      await Store.remove('childModeNow');
      if (!mounted) return;
      goTo(context, const WelcomeScreen());
      toast(context, tr('Your account was deleted', 'حسابك اتمسح'), above: 16);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = switch (e.code) {
          'WRONG_PASSWORD' => tr('The password is wrong', 'كلمة السر غلط'),
          'GOOGLE_MISMATCH' => tr(
            'Use the Google account you log in to GoPlay with',
            'استخدم حساب جوجل اللي بتدخل بيه GoPlay',
          ),
          _ => e.friendly,
        };
      });
    }
  }

  Future<void> _withGoogle() async {
    setState(() => busy = true);
    try {
      final t = await GoogleAuth.idToken();
      if (t == null) return setState(() => busy = false); // closed Google's window
      await _delete(googleToken: t);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = tr("Google didn't answer. Try again.", 'جوجل مردش. جرّب تاني.');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = me;
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(tr('Delete account', 'مسح الحساب'), onBack: () => Navigator.of(context).pop()),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  children: [
                    const Center(child: Text('🗑️', style: TextStyle(fontSize: 64))),
                    const SizedBox(height: 10),
                    Text(
                      tr('Delete your GoPlay account?', 'تمسح حساب GoPlay بتاعك؟'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1EF),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _line('👧', tr('Your children, their rules and schedules', 'أطفالك وقواعدهم ومواعيدهم')),
                          _line('📊', tr('All screen time history', 'كل تاريخ وقت الشاشة')),
                          _line('🔔', tr('Your notifications', 'الإشعارات بتاعتك')),
                          _line(
                            '📱',
                            tr("Your children's phones are disconnected and unlocked", 'تليفونات أطفالك هتتفصل وتتفتح'),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tr("This can't be undone.", 'ده مينفعش يرجع تاني.'),
                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: red),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (m == null && error == null)
                      const Center(child: CircularProgressIndicator())
                    else if (m == null)
                      Text(
                        error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: red, fontWeight: FontWeight.w700),
                      )
                    else if (m.hasPassword) ...[
                      Text(
                        tr('To be sure it is you, type your password.', 'عشان نتأكد إنه انت، اكتب كلمة السر.'),
                        style: const TextStyle(fontSize: 14.5, color: grey, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: password,
                        obscureText: !show,
                        onChanged: (_) => error == null ? null : setState(() => error = null),
                        onSubmitted: (_) => busy ? null : _delete(),
                        decoration: InputDecoration(
                          labelText: tr('Account password', 'كلمة سر الحساب'),
                          errorText: error,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(show ? Icons.visibility_off_rounded : Icons.visibility_rounded, color: grey),
                            onPressed: () => setState(() => show = !show),
                          ),
                        ),
                      ),
                    ] else ...[
                      Text(
                        tr(
                          'Your account uses Google. Confirm with the same Google account.',
                          'حسابك بجوجل. أكّد بنفس حساب جوجل.',
                        ),
                        style: const TextStyle(fontSize: 14.5, color: grey, fontWeight: FontWeight.w600),
                      ),
                      if (error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            error!,
                            style: const TextStyle(color: red, fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              if (m != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: SizedBox(
                    height: 56,
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: red,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: busy ? null : (m.hasPassword ? _delete : _withGoogle),
                      child: busy
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                            )
                          : Text(
                              m.hasPassword
                                  ? tr('Delete my account', 'امسح حسابي')
                                  : tr('Confirm with Google and delete', 'أكّد بجوجل وامسح'),
                              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                            ),
                    ),
                  ),
                ),
              if (m != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextButton(
                    onPressed: busy ? null : () => Navigator.of(context).pop(),
                    child: Text(
                      tr('Keep my account', 'سيب حسابي'),
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: navy),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(String emoji, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(emoji, style: const TextStyle(fontSize: 17)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 14.5, color: navy, fontWeight: FontWeight.w700, height: 1.3),
          ),
        ),
      ],
    ),
  );
}
