// Limits & schedules: AM / PM must be clear, so 1 PM is never saved instead of 1 AM without the parent noticing.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goplay_test/api.dart';
import 'package:goplay_test/lang.dart';
import 'package:goplay_test/screens/limits_screen.dart';
import 'package:goplay_test/server.dart';
import 'package:goplay_test/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('how long a schedule locks the phone', () {
    expect(lockedMinutes('01:00', '05:00'), 4 * 60);
    expect(lockedMinutes('13:00', '05:00'), 16 * 60);
    expect(lockedMinutes('21:00', '07:00'), 10 * 60);
    expect(lockedMinutes('08:00', '14:00'), 6 * 60);
  });

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (family, file, weights) in [
      ('Nunito', 'Nunito', ['400', '600', '700', '800', '900']),
      (arabicFont, 'BalooBhaijaan2', ['400', '600', '700', '800']),
    ]) {
      final f = FontLoader(family);
      for (final w in weights) {
        f.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$file-$w.ttf').readAsBytesSync())));
      }
      await f.load();
    }
  });

  for (final lang in ['en', 'ar']) {
    for (final size in const [Size(320, 568), Size(400, 850), Size(1280, 800)]) {
      testWidgets('Bedtime 9 PM, tap 1: 1 PM is shown and asked about ($lang ${size.width.toInt()})', (t) async {
        final sent = <Map<String, dynamic>>[];
        late HttpServer srv;
        await t.runAsync(() async {
          HttpOverrides.global = null;
          srv = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
          Server.url = 'http://127.0.0.1:${srv.port}/api/v1';
          Api.token = 'x.${base64Url.encode(utf8.encode('{"id":"p1"}')).replaceAll('=', '')}.y';
          srv.listen((q) async {
            final body = await utf8.decodeStream(q);
            if (q.method == 'PATCH') sent.add(jsonDecode(body) as Map<String, dynamic>);
            final bedtime = {
              'id': 's1',
              'name': 'Bedtime',
              'icon': '🌙',
              'start': '21:00',
              'end': '05:00',
              'enabled': true,
              'days': ['SAT', 'SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI'],
            };
            q.response.headers.contentType = ContentType.json;
            q.response.write(
              jsonEncode({
                'data': q.uri.path.endsWith('/schedules')
                    ? [bedtime]
                    : q.method == 'PATCH'
                    ? bedtime
                    : {
                        'lockState': 'OPEN',
                        'delivered': true,
                        'schedules': <Object>[],
                        'today': {'usedMin': 0, 'limitMin': 180, 'earnedMin': 0, 'bonusMin': 0, 'allowedMin': 180},
                        'rules': {'schoolDayLimitMin': 180, 'weekendLimitMin': 240},
                      },
              }),
            );
            await q.response.close();
          });
        });
        addTearDown(() => srv.close(force: true));
        Lang.notifier.value = lang;
        addTearDown(() => Lang.notifier.value = 'en');
        t.view.physicalSize = size * 2;
        t.view.devicePixelRatio = 2;
        addTearDown(t.view.reset);

        final key = GlobalKey();
        Future<void> settle() async {
          for (var i = 0; i < 6; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 100));
            await t.pump(const Duration(milliseconds: 200));
          }
          expect(t.takeException(), isNull); // nothing overflows
        }

        Future<void> shot(String name) async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
          final png = await img.toByteData(format: ui.ImageByteFormat.png);
          File('build/screen_shots/times_${name}_${lang}_${size.width.toInt()}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        }

        await t.runAsync(() async {
          // real time: the screens talk to the small server above
          await t.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                theme: theme,
                builder: (_, child) =>
                    Directionality(textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr, child: child!),
                home: LimitsScreen(Child('c1', 'Ali', 'AGE_6_8', 'k3_boy_red', const [])),
              ),
            ),
          );
          await settle();
          final pm = tr('PM', 'م'), am = tr('AM', 'ص');
          await t.scrollUntilVisible(
            find.textContaining('9:00 $pm – 5:00 $am'),
            100,
            scrollable: find.byType(Scrollable).first,
          );
          await settle();
          await shot('list');
          await t.tap(find.textContaining('9:00 $pm – 5:00 $am'));
          await settle();

          // the clock: tap 1 and leave PM as it is, as the parent did
          await t.scrollUntilVisible(find.text('9:00 $pm'), 80, scrollable: find.byType(Scrollable).first);
          await t.tap(find.text('9:00 $pm'));
          await settle();
          final dial = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Dial');
          final r = t.getSize(dial).shortestSide / 2 * .75;
          await t.tapAt(t.getCenter(dial) + Offset(r * sin(pi / 6), -r * cos(pi / 6)));
          await settle();
          await t.tap(find.text('OK'));
          await settle();
          expect(find.text('1:00 $pm'), findsOneWidget);
          expect(find.textContaining(tr('Locked for 16 hours', 'مقفول 16 ساعة')), findsOneWidget);
          await shot('editor');

          // Save asks first, and "No" sends nothing
          await t.tap(find.text(tr('Save', 'احفظ')));
          await settle();
          await shot('ask');
          await t.tap(find.text(tr('No, change the times', 'لأ، أغيّر الوقت')));
          await settle();
          expect(sent, isEmpty);
          await t.tap(find.text(tr('Save', 'احفظ')));
          await settle();
          await t.tap(find.text(tr('Yes, save it', 'أيوه، احفظ')));
          await settle();
          expect(sent.single['start'], '13:00');
        });
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 12));
      });
    }
  }
}
