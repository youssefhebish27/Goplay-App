// Finds the GoPlay server (the laptop) on the Wi-Fi or hotspot, so its address can change.
// The same file is in goplay-pairing-parent, goplay-pairing-child and goplay-test.
//
// 1. Try the address that worked last time, then the one the app was built with (API_URL).
// 2. Ask the whole network "GOPLAY?" in one message (UDP broadcast, port 5001); the server answers. Under a second.
// 3. No answer (some networks block broadcasts) → knock on port 5000 of every address on this phone's network.
//    On a new network the first answers come late, so a second, slower round follows.
// 4. Still nothing → the parent types the laptop's address (npm run demo prints it).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'lang.dart';

class Server {
  static const port = 5000;
  static const discoveryPort = 5001;

  /// --dart-define=API_URL=http://192.168.1.13:5000/api/v1 (optional now). "test" = the child app's fake server.
  static const built = String.fromEnvironment('API_URL');

  /// The server in use, for example http://192.168.43.120:5000/api/v1
  static String url = built;

  /// Saves the address on the phone, so the next launch finds it at once. main.dart can set these to the app's own
  /// storage; without them a small file in the app's cache folder is used.
  static Future<String?> Function()? load;
  static Future<void> Function(String url)? save;

  static File get _file => File('${Directory.systemTemp.path}/goplay_server.txt');

  static Future<String?> _saved() async {
    if (load != null) return load!();
    try {
      return (await _file.readAsString()).trim();
    } catch (_) {
      return null;
    }
  }

  static String base(String host) => 'http://$host:$port/api/v1';

  /// "192.168.43.120" from the full address (shown on the "can't find" page).
  static String get host => Uri.tryParse(url)?.host ?? '';

  /// Built for the online server (--dart-define=API_URL=https://…): that address only, no search on the Wi-Fi.
  static bool get online => built.startsWith('https://');

  /// Finds the server and sets [url]. False when no server answered.
  static Future<bool> find() async {
    // The online server may be waking up (free plan, about 50 s): the requests wait for it, no laptop search.
    if (online) return _use(built);
    final saved = await _saved();
    for (final u in {if (saved != null && saved.isNotEmpty) saved, if (built.isNotEmpty && built != 'test') built}) {
      if (await _isGoPlay(u)) return _use(u);
    }
    final heard = await _askEveryone();
    if (heard != null && await _isGoPlay(heard)) return _use(heard);
    for (final wait in const [Duration(milliseconds: 1200), Duration(milliseconds: 3000)]) {
      final found = await _scan(wait);
      if (found != null) return _use(found);
    }
    return false;
  }

  /// The parent typed an address: "192.168.43.120", "192.168.43.120:5000" or a full URL.
  static Future<bool> tryTyped(String text) async {
    var t = text.trim();
    if (t.isEmpty) return false;
    if (!t.startsWith('http')) t = 'http://$t';
    final uri = Uri.tryParse(t);
    if (uri == null || uri.host.isEmpty) return false;
    final u = base(uri.host).replaceFirst(':$port', ':${uri.hasPort ? uri.port : port}');
    return await _isGoPlay(u) && await _use(u);
  }

  static Future<bool> _use(String u) async {
    url = u;
    try {
      if (save != null) {
        await save!(u);
      } else {
        await _file.writeAsString(u);
      }
    } catch (_) {}
    return true;
  }

  /// Sends "GOPLAY?" to every device on the network (3 tries); the server answers "GOPLAY 5000".
  static Future<String?> _askEveryone() async {
    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;
      final targets = <String>{'255.255.255.255'};
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        for (final a in ni.addresses.where((a) => !a.isLoopback)) {
          final p = a.address.split('.');
          targets.add('${p[0]}.${p[1]}.${p[2]}.255');
        }
      }
      final answer = Completer<String>();
      final s = socket;
      s.listen((event) {
        if (event != RawSocketEvent.read) return;
        final d = s.receive();
        if (d == null || answer.isCompleted) return;
        final text = utf8.decode(d.data, allowMalformed: true).trim();
        if (!text.startsWith('GOPLAY ')) return;
        final p = int.tryParse(text.substring(7)) ?? port;
        answer.complete('http://${d.address.address}:$p/api/v1');
      });
      for (var i = 0; i < 3 && !answer.isCompleted; i++) {
        for (final t in targets) {
          try {
            s.send(utf8.encode('GOPLAY?'), InternetAddress(t), discoveryPort);
          } catch (_) {}
        }
        await Future.any([answer.future, Future<void>.delayed(const Duration(milliseconds: 700))]);
      }
      return answer.isCompleted ? await answer.future : null;
    } catch (_) {
      return null;
    } finally {
      socket?.close();
    }
  }

  /// GET /health answers { data: { status: "ok" } } → it is our server.
  static Future<bool> _isGoPlay(String u, {Duration wait = const Duration(milliseconds: 2500)}) async {
    final client = HttpClient()..connectionTimeout = wait;
    try {
      final req = await client.getUrl(Uri.parse('$u/health')).timeout(wait);
      final res = await req.close().timeout(wait);
      final body = await res.transform(utf8.decoder).join().timeout(wait);
      return res.statusCode == 200 && body.contains('"ok"');
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Every address on this phone's networks (192.168.x first), the phone itself left out.
  static Future<List<String>> _neighbours() async {
    final mine = <InternetAddress>[];
    try {
      for (final ni in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
        mine.addAll(ni.addresses.where((a) => !a.isLoopback));
      }
    } catch (_) {}
    mine.sort((a, b) => (a.address.startsWith('192.168.') ? 0 : 1) - (b.address.startsWith('192.168.') ? 0 : 1));
    final hosts = <String>[];
    for (final a in mine) {
      final p = a.address.split('.');
      for (var i = 1; i < 255; i++) {
        final h = '${p[0]}.${p[1]}.${p[2]}.$i';
        if (h != a.address && !hosts.contains(h)) hosts.add(h);
      }
    }
    return hosts;
  }

  /// Knocks on port 5000 of every neighbour, 32 at a time; the first that is GoPlay wins.
  static Future<String?> _scan(Duration wait) async {
    final hosts = await _neighbours();
    for (var i = 0; i < hosts.length; i += 32) {
      final batch = hosts.sublist(i, i + 32 > hosts.length ? hosts.length : i + 32);
      final open = await Future.wait(
        batch.map((h) async {
          try {
            final s = await Socket.connect(h, port, timeout: wait);
            s.destroy();
            return h;
          } catch (_) {
            return null;
          }
        }),
      );
      for (final h in open.whereType<String>()) {
        if (await _isGoPlay(base(h))) return base(h);
      }
    }
    return null;
  }
}

/// Shows [child] once the server is found. Quiet for the first moment, then "Looking for the GoPlay server…",
/// and if nothing answers, a box for the laptop's address.
class ServerGate extends StatefulWidget {
  final Widget child;

  /// Runs once the server is found (the child phone gives the new address to the lock module).
  final Future<void> Function()? onReady;
  const ServerGate({super.key, required this.child, this.onReady});

  @override
  State<ServerGate> createState() => _ServerGateState();
}

class _ServerGateState extends State<ServerGate> {
  var _state = 'quiet'; // quiet → looking → missing → ready
  final _typed = TextEditingController();
  var _wrongTyped = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _look();
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  Future<void> _look() async {
    setState(() => _state = 'quiet');
    final slow = Timer(const Duration(milliseconds: 1200), () {
      if (mounted && _state == 'quiet') setState(() => _state = 'looking');
    });
    final ok = await Server.find();
    slow.cancel();
    if (!mounted) return;
    if (!ok && _typed.text.isEmpty) _typed.text = Server.host;
    if (ok) await _ready();
    if (mounted) setState(() => _state = ok ? 'ready' : 'missing');
  }

  Future<void> _useTyped() async {
    setState(() => _busy = true);
    final ok = await Server.tryTyped(_typed.text);
    if (ok) await _ready();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _wrongTyped = !ok;
      if (ok) _state = 'ready';
    });
  }

  Future<void> _ready() async {
    try {
      await widget.onReady?.call();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_state == 'ready') return widget.child;
    final t = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: switch (_state) {
                'quiet' => const SizedBox.shrink(),
                'looking' => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 20),
                    Text(
                      tr('Looking for the GoPlay server…', 'بندوّر على سيرفر GoPlay…'),
                      style: t.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        'This phone and the laptop must be on the same Wi-Fi or hotspot.',
                        'التليفون واللابتوب لازم يكونوا على نفس الواي فاي أو الهوت سبوت.',
                      ),
                      style: t.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                _ => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('📡', style: TextStyle(fontSize: 48), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    Text(
                      tr("Can't find the GoPlay server", 'مش لاقيين سيرفر GoPlay'),
                      style: t.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr(
                        'Check that the server is running on the laptop (npm run demo) and that this phone is on the '
                            'same Wi-Fi or hotspot. Or type the address the laptop shows.',
                        'اتأكد إن السيرفر شغال على اللابتوب (npm run demo) وإن التليفون ده على نفس الواي فاي '
                            'أو الهوت سبوت. أو اكتب العنوان اللي ظاهر على اللابتوب.',
                      ),
                      style: t.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _typed,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      onSubmitted: (_) => _useTyped(),
                      decoration: InputDecoration(
                        labelText: tr('Laptop address', 'عنوان اللابتوب'),
                        hintText: '192.168.43.120',
                        errorText: _wrongTyped
                            ? tr('No GoPlay server at this address', 'مفيش سيرفر GoPlay على العنوان ده')
                            : null,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _busy ? null : _useTyped,
                      child: Text(_busy ? tr('Checking…', 'بنتأكد…') : tr('Use this address', 'استخدم العنوان ده')),
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: _busy ? null : _look, child: Text(tr('Search again', 'دوّر تاني'))),
                  ],
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}
