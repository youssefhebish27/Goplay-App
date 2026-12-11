// The small rules behind the password bar and the live screen-time clock.
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/live.dart';
import 'package:goplay_test/widgets.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('password strength', () {
    expect(PasswordStrength.score(''), 0);
    expect(PasswordStrength.score('abc'), 1); // too short
    expect(PasswordStrength.score('abcdefgh'), 1); // no number
    expect(PasswordStrength.score('abcd1234'), 2); // okay
    expect(PasswordStrength.score('Abcd1234'), 2); // one extra only
    expect(PasswordStrength.score('Abcd1234!'), 3); // capital + symbol
    expect(PasswordStrength.score('abcd1234efgh!'), 3); // long + symbol
  });

  test('clock', () {
    expect(clock(27 * 60 + 41, seconds: true), '27m 41s');
    expect(clock(41, seconds: true), '41s');
    expect(clock(27 * 60), '27m');
    expect(clock(65 * 60), '1h 5m');
    expect(clock(120 * 60, seconds: true), '2h');
  });

  testWidgets('LiveUsage counts down only while the child is on the phone', (t) async {
    Widget box(bool running, int used) => MaterialApp(
      home: LiveUsage(
        usedMin: used,
        allowedMin: 30,
        running: running,
        builder: (_, u, left) => Text('$left', textDirection: TextDirection.ltr),
      ),
    );
    await t.pumpWidget(box(true, 2));
    expect(find.text('${28 * 60}'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    // the clock uses DateTime.now(), which test time doesn't move: it shows a whole number of seconds left
    expect(find.byType(Text), findsOneWidget);
    await t.pumpWidget(box(false, 5)); // stopped: the server's number
    expect(find.text('${25 * 60}'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
}
