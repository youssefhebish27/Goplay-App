// The Change PIN steps: typing, a weak PIN, a wrong confirm (stays on the same step) and Back.
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/lang.dart';
import 'package:goplay_test/screens/settings_screens.dart';
import 'package:goplay_test/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> type(WidgetTester t, String pin) async {
    for (final d in pin.split('')) {
      await t.tap(find.text(d));
      await t.pump();
    }
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('new PIN, then confirm', (t) async {
    Lang.notifier.value = 'en';
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: theme, home: const ChangePinScreen(startAt: 1)));
    await t.pump(const Duration(seconds: 1));

    await type(t, '1234');
    expect(find.text('Choose a PIN that is harder to guess'), findsOneWidget);
    expect(find.text('Create a new PIN'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));

    await type(t, '2580');
    expect(find.text('Confirm your new PIN'), findsOneWidget);
    expect(find.text('Create a new PIN'), findsNothing);

    await type(t, '2581');
    expect(find.text("The PINs don't match. Type it again."), findsOneWidget);
    expect(find.text('Confirm your new PIN'), findsOneWidget);
    await t.pump(const Duration(seconds: 1));

    await t.binding.handlePopRoute(); // Android Back: one step back, not out
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Create a new PIN'), findsOneWidget);
  });
}
