// Live updates for the parent's app: one open GET /live (Server-Sent Events) while a parent is logged in.
// The server writes "changed {childId}" the moment a child's data changes (the phone locked, hero, time used,
// protection …) and "notification {…}" for a new bell item. Screens listen to [Live.events] and reload,
// so nobody has to pull down to refresh. Dropped → it connects again after 3 s.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'api.dart';
import 'server.dart';
import 'lang.dart';

class LiveEvent {
  final String type; // changed · notification · hello
  final Map<String, dynamic> data;
  const LiveEvent(this.type, this.data);
  String? get childId => data['childId'] as String?;
}

class Live {
  static final _events = StreamController<LiveEvent>.broadcast();

  /// Every live event while a parent is logged in.
  static Stream<LiveEvent> get events => _events.stream;

  /// Only "something about this child changed" (or any child when [childId] is null).
  static Stream<LiveEvent> changes([String? childId]) => events.where(
    (e) =>
        e.type == 'hello' ||
        ((e.type == 'changed' || e.type == 'notification') && (childId == null || e.childId == childId)),
  );

  static HttpClient? _client;
  static bool _running = false;
  static String? _token;
  static bool _reconnectNow = false;
  static AppLifecycleListener? _life;

  /// Back from the background: Android may have dropped the connection without a word, so open a fresh one
  /// now (not after the 60 s timeout) and let every screen reload at once.
  static void _watchResume() {
    _life ??= AppLifecycleListener(
      onResume: () {
        if (!_running || _token == null) return;
        _events.add(const LiveEvent('hello', {}));
        _reconnectNow = true;
        _client?.close(force: true);
      },
    );
  }

  /// Starts (once) for the logged-in parent. Safe to call from every parent screen.
  static void start() {
    if (_running && _token == Api.token) return;
    stop();
    if (Api.token == null) return;
    _running = true;
    _token = Api.token;
    _watchResume();
    unawaited(_loop(_token!));
  }

  /// Log out: close the connection.
  static void stop() {
    _running = false;
    _token = null;
    _client?.close(force: true);
    _client = null;
  }

  static Future<void> _loop(String token) async {
    while (_running && _token == token) {
      try {
        final client = _client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
        final req = await client.getUrl(Uri.parse('${Server.url}/live'));
        req.headers
          ..set('Authorization', 'Bearer $token')
          ..set('Accept', 'text/event-stream');
        final res = await req.close();
        if (res.statusCode == 401) {
          stop(); // logged out / password changed: the next screen sends the parent to log in
          return;
        }
        if (res.statusCode == 200) {
          String? type;
          await for (final line
              in res.transform(utf8.decoder).transform(const LineSplitter()).timeout(const Duration(seconds: 60))) {
            if (line.startsWith('event: ')) {
              type = line.substring(7).trim();
            } else if (line.startsWith('data: ') && type != null) {
              Map<String, dynamic> data = {};
              try {
                data = (jsonDecode(line.substring(6)) as Map).cast<String, dynamic>();
              } catch (_) {}
              _events.add(LiveEvent(type, data));
              type = null;
            }
          }
        }
      } catch (_) {
        // no Wi-Fi / server restarting / 60 s without a ping
      }
      _client?.close(force: true);
      if (_reconnectNow) {
        _reconnectNow = false; // back from the background: at once
      } else if (_running && _token == token) {
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }
  }
}

/// For parent screens: reload when the server says something changed (a short pause joins bursts into one reload).
/// Call [listenLive] in initState.
mixin LiveReload<T extends StatefulWidget> on State<T> {
  StreamSubscription<LiveEvent>? _live;
  Timer? _soon, _later;

  /// A timed state (locked for 30 minutes, opened until 10:30 PM) ends by itself: read again right after it.
  void reloadAt(Iterable<DateTime?> times, Future<void> Function() reload) {
    _later?.cancel();
    final left = [for (final t in times) ?t?.difference(DateTime.now())].where((d) => !d.isNegative).toList()..sort();
    if (left.isEmpty) return;
    _later = Timer(left.first + const Duration(seconds: 2), () {
      if (mounted) reload();
    });
  }

  void listenLive(Future<void> Function() reload, {String? childId}) {
    Live.start();
    _live = Live.changes(childId).listen((_) {
      _soon?.cancel();
      _soon = Timer(const Duration(milliseconds: 250), () {
        if (mounted) reload();
      });
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    _soon?.cancel();
    _later?.cancel();
    super.dispose();
  }
}

/// The child's time, counting on live between server updates: while the child is on the phone ([running]),
/// the seconds used go up (and the time left goes down) every second; each new number from the server
/// puts it right again. [builder] gets the seconds used and left.
class LiveUsage extends StatefulWidget {
  final int usedMin, allowedMin;
  final bool running;
  final Widget Function(BuildContext context, int usedSec, int leftSec) builder;
  const LiveUsage({
    super.key,
    required this.usedMin,
    required this.allowedMin,
    required this.running,
    required this.builder,
  });

  @override
  State<LiveUsage> createState() => _LiveUsageState();
}

class _LiveUsageState extends State<LiveUsage> {
  late int base = widget.usedMin * 60; // seconds used at [at]
  DateTime at = DateTime.now();
  Timer? tick;

  /// A phone in use reports every 30 s. Nothing new for 90 s = it stopped without a word: stop counting too.
  static const _silent = 90;

  int get used {
    final s = base + (widget.running ? DateTime.now().difference(at).inSeconds.clamp(0, _silent) : 0);
    return s.clamp(0, widget.allowedMin * 60);
  }

  @override
  void initState() {
    super.initState();
    _timer();
  }

  @override
  void didUpdateWidget(LiveUsage old) {
    super.didUpdateWidget(old);
    final now = used, server = widget.usedMin * 60;
    // the server counts whole minutes: keep our seconds if they agree with it, so the number never jumps back
    base = old.running && widget.running && now >= server && now < server + 60 ? now : server;
    at = DateTime.now();
    _timer();
  }

  void _timer() {
    tick?.cancel();
    tick = widget.running ? Timer.periodic(const Duration(seconds: 1), (_) => setState(() {})) : null;
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final u = used;
    return widget.builder(context, u, widget.allowedMin * 60 - u);
  }
}

/// "27m 41s" while it counts, "27m" / "1h 5m" otherwise.
String clock(int sec, {bool seconds = false}) {
  final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
  if (seconds && h == 0) {
    final ss = s.toString().padLeft(2, '0');
    if (Lang.ar) return m == 0 ? '$s ث' : '$m د $ss ث';
    return m == 0 ? '${s}s' : '${m}m ${ss}s';
  }
  return hm(sec ~/ 60);
}
