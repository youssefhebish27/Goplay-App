// Renders the lock screen at many screen sizes (small phone → tablet, portrait and landscape),
// fails on any overflow, and saves a picture of each for a look (build/lock_shots/*.png).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/screens/lock_screen.dart';
import 'package:goplay_test/theme.dart';
import 'package:goplay_test/widgets.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _fonts() async {
  final f = FontLoader('Nunito');
  for (final w in ['400', '600', '700', '800', '900']) {
    final file = File('assets/fonts/Nunito-$w.ttf');
    if (file.existsSync()) f.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await f.load();
}

void main() {
  final sizes = {
    'phone_small': const Size(320, 568),
    'phone': const Size(360, 740),
    'phone_overlay': const Size(360, 724),
    'phone_landscape': const Size(740, 360),
    'tablet': const Size(800, 1280),
    'tablet_landscape': const Size(1280, 800),
  };
  final states = {
    'paused': {'state': 'MANUAL', 'until': DateTime.now().add(const Duration(minutes: 30)).millisecondsSinceEpoch},
    'bedtime': {
      'state': 'SCHEDULE',
      'name': 'Bedtime',
      'until': DateTime.now().add(const Duration(hours: 9)).millisecondsSinceEpoch,
    },
    'timeup': {'state': 'TIME_UP'},
  };

  setUpAll(() async {
    await _fonts();
    await HeroFace.loadPoses(); // the real pose pictures (sleep, break, star)
  });

  for (final st in states.entries) {
    for (final sz in sizes.entries) {
      testWidgets('${st.key} ${sz.key}', (t) async {
        final state = {
          ...st.value,
          'kidsCallMe': 'Dad',
          'childName': 'Ali',
          'character': 'k2_boy_green',
          'parentPhone': '01000000000',
        };
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('goplay/lock'),
          (c) async => c.method == 'getState' ? state : null,
        );
        t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('goplay/lock/events'),
          (c) async => null, // listen / cancel: no events in the test
        );
        t.view.physicalSize = sz.value * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);
        final key = GlobalKey();
        await t.runAsync(() async {
          await t.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(theme: theme, home: const LockScreen()),
            ),
          );
          // let the pictures decode
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e);
          }
        });
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100)); // frame by frame: the night colours fade in
        }
        await t.runAsync(() async {
          for (final e in find.byType(Image).evaluate()) {
            await precacheImage((e.widget as Image).image, e); // the hero picture shown after the state arrived
          }
        });
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull);
        await t.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 1);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          Directory('build/lock_shots').createSync(recursive: true);
          File('build/lock_shots/${st.key}_${sz.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
        });
        await t.pumpWidget(const SizedBox()); // stop the timers
      });
    }
  }
}
