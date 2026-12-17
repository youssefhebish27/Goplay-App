// F3 step 3 of 4: P-09 Set up your Reward Shop → P-10 New / Edit reward (+ P-10x errors).
// The picked rewards are saved on the server (/rewards) when the parent taps Continue; going back and
// changing them updates the same rewards. No picture for now — each reward has an emoji instead.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../setup.dart';
import '../theme.dart';
import '../widgets.dart';
import 'connect_screen.dart';
import 'rules_screen.dart';
import 'setup_exit.dart';
import '../lang.dart';

/// One reward in the shop.
class RewardItem {
  String emoji, name;
  int points;
  bool selected;
  final bool custom; // made by the parent (can be deleted); the 6 starters can only be edited
  String? serverId; // set once saved on the server
  RewardItem(this.emoji, this.name, this.points, {this.selected = false, this.custom = false});
}

/// The 6 starter rewards (3 picked, like the design).
List<RewardItem> starterRewards() => [
  RewardItem('🍕', tr('Pick dinner tonight', 'اختار عشا النهارده'), 50, selected: true),
  RewardItem('🎬', tr('Family Movie Night', 'سهرة فيلم مع العيلة'), 100, selected: true),
  RewardItem('🍪', tr('Favorite Snack', 'التسالي المفضلة'), 30),
  RewardItem('⚽', tr('Outdoor Activity', 'خروجة برّه'), 80, selected: true),
  RewardItem('🎲', tr('Board Game Time', 'وقت لعبة جماعية'), 60),
  RewardItem('🧸', tr('Small Toy Surprise', 'لعبة صغيرة مفاجأة'), 150),
];

class RewardShopScreen extends StatefulWidget {
  final Child child;
  const RewardShopScreen(this.child, {super.key});

  @override
  State<RewardShopScreen> createState() => _RewardShopScreenState();
}

class _RewardShopScreenState extends State<RewardShopScreen> {
  final rewards = Setup.draft.rewards;
  final List<RewardItem> removed = []; // deleted here, still to delete on the server
  bool busy = false;

  @override
  void initState() {
    super.initState();
    Setup.askCode(widget.child.id); // the next screen's QR code is ready before it opens
  }

  /// Picked → saved (new or changed) · not picked or deleted → removed from the server.
  Future<void> _save() async {
    setState(() => busy = true);
    try {
      final save = [
        for (final r in rewards)
          if (r.selected) r,
      ];
      final gone = [
        for (final r in rewards)
          if (!r.selected && r.serverId != null) r,
      ];
      final ids = await Api.saveRewards(
        [
          for (final r in save) {'id': ?r.serverId, 'title': r.name, 'emoji': r.emoji, 'points': r.points},
        ],
        [
          for (final r in [...gone, ...removed]) ?r.serverId,
        ],
      );
      for (final (i, r) in save.indexed) {
        r.serverId = ids[i];
      }
      for (final r in gone) {
        r.serverId = null;
      }
      removed.clear();
      if (mounted) goTo(context, ConnectScreen(widget.child));
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _open([RewardItem? edit]) async {
    final result = await Navigator.of(context)
        .push<RewardEditResult>(MaterialPageRoute(builder: (_) => RewardEditScreen(edit: edit)));
    if (result == null || !mounted) return;
    setState(() {
      if (result.deleted) {
        rewards.remove(edit);
        removed.add(edit!);
      } else if (edit == null) {
        rewards.add(result.item..selected = true); // a new reward is picked at once
      }
    });
    toast(
      context,
      result.deleted
          ? tr('Reward deleted', 'الجايزة اتمسحت')
          : (edit == null ? tr('Reward added', 'الجايزة اتضافت') : tr('Reward saved', 'الجايزة اتحفظت')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = rewards.where((r) => r.selected).length;
    final wide = isWide(context);
    final continueButton = BigButton(
      n == 0 ? tr('Continue without rewards', 'كمّل من غير جوايز') : tr('Continue · $n selected', 'كمّل · اخترت $n'),
      busy: busy,
      onTap: busy ? null : _save,
    );
    return SetupBack(
      onBack: () => goTo(context, const RulesScreen()),
      child: Scaffold(
        body: SafeArea(
          child: PhoneWidth(
            maxWidth: wide ? 1000 : 560,
            child: Column(
              children: [
                TopBar(
                  tr('Reward Shop', 'متجر الجوايز'),
                  onBack: () => goTo(context, const RulesScreen()),
                  end: Setup.draft.fromHome ? CloseSquareButton(onTap: () => leaveSetup(context)) : null,
                ),
                const StepBar(3),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    children: [
                      Text(
                        tr('Set up your Reward Shop', 'جهّز متجر الجوايز'),
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr('Choose rewards your kids can buy with points.', 'اختار جوايز ولادك يقدروا ياخدوها بالنقط.'),
                        style: TextStyle(fontSize: 14.5, color: grey),
                      ),
                      const SizedBox(height: 16),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: wide ? 3 : 2,
                          mainAxisSpacing: 12,
                          crossAxisSpacing: 12,
                          mainAxisExtent: 160, // the same card height on phone and tablet (room for a 2-line name)
                        ),
                        children: [
                          for (final r in rewards)
                            _RewardTile(
                              r,
                              onTap: () => setState(() => r.selected = !r.selected),
                              onEdit: () => _open(r),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  constraints: BoxConstraints(maxWidth: wide ? 760 : 560),
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: wide
                      // tablet sideways: the two buttons side by side, so more cards fit
                      ? Row(
                          children: [
                            Expanded(
                              child: BigButton(
                                tr('+ Add custom reward', '+ ضيف جايزة من عندك'),
                                outlined: true,
                                onTap: () => _open(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: continueButton),
                          ],
                        )
                      : Column(
                          children: [
                            BigButton(
                              tr('+ Add custom reward', '+ ضيف جايزة من عندك'),
                              outlined: true,
                              onTap: () => _open(),
                            ),
                            const SizedBox(height: 10),
                            continueButton,
                          ],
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

class _RewardTile extends StatelessWidget {
  final RewardItem reward;
  final VoidCallback onTap, onEdit;
  const _RewardTile(this.reward, {required this.onTap, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final r = reward;
    return Material(
      color: r.selected ? const Color(0xFFEEF6FF) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: r.selected ? blue : Colors.transparent, width: 2.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.emoji, style: const TextStyle(fontSize: 30)),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 4),
                    child: r.selected
                        ? const CircleAvatar(
                            radius: 13,
                            backgroundColor: blue,
                            child: Icon(Icons.check, size: 17, color: Colors.white),
                          )
                        : Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: line, width: 2),
                            ),
                          ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                known(r.name),
                maxLines: 2, // tr("Pick dinner tonight", 'اختار عشا النهارده') fits on two lines instead of being cut
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14.5, height: 1.15, fontWeight: FontWeight.w800, color: navy),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(12)),
                    child: Text(
                      tr('⭐ ${r.points}', '⭐ ${r.points}'),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: onEdit,
                    tooltip: tr('Edit reward', 'عدّل الجايزة'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 20, color: grey),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RewardEditResult {
  final RewardItem item;
  final bool deleted;
  const RewardEditResult(this.item, {this.deleted = false});
}

/// P-10 New reward (or Edit reward from the pencil) + P-10x errors on the same screen.
class RewardEditScreen extends StatefulWidget {
  final RewardItem? edit;
  const RewardEditScreen({super.key, this.edit});

  @override
  State<RewardEditScreen> createState() => _RewardEditScreenState();
}

class _RewardEditScreenState extends State<RewardEditScreen> {
  static const icons = ['🎁', '🍦', '🍕', '🎬', '🍪', '⚽', '🎲', '🧸', '🎮', '📚', '🎨', '🚲', '🏊', '🎡', '🍔', '🏀'];

  late final name = TextEditingController(text: known(widget.edit?.name ?? ''));
  late final points = TextEditingController(text: widget.edit == null ? '' : '${widget.edit!.points}');
  late String emoji = widget.edit?.emoji ?? '🎁';
  String? nameError, pointsError;

  bool get editing => widget.edit != null;

  @override
  void dispose() {
    name.dispose();
    points.dispose();
    super.dispose();
  }

  void _save() {
    final n = name.text.trim();
    final p = int.tryParse(points.text) ?? 0;
    setState(() {
      nameError = n.length < 2 || n.length > 40
          ? tr('Give the reward a name (2–40 characters)', 'سمّي الجايزة (من 2 لـ 40 حرف)')
          : null;
      pointsError = p < 10 || p > 5000
          ? tr('Points must be between 10 and 5,000', 'النقط لازم تبقى من 10 لـ 5,000')
          : null;
    });
    if (nameError != null || pointsError != null) return;
    final e = widget.edit;
    if (e != null) {
      e
        ..emoji = emoji
        ..name = n
        ..points = p;
      Navigator.pop(context, RewardEditResult(e));
    } else {
      Navigator.pop(context, RewardEditResult(RewardItem(emoji, n, p, custom: true)));
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          tr('Delete this reward?', 'تمسح الجايزة دي؟'),
          style: TextStyle(fontWeight: FontWeight.w900, color: navy),
        ),
        content: Text(
          tr('"${known(widget.edit!.name)}" leaves the shop.', '"${known(widget.edit!.name)}" هتتشال من المتجر.'),
          style: const TextStyle(fontSize: 15, color: grey),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel', 'إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: red),
            onPressed: () => Navigator.pop(c, true),
            child: Text(tr('Delete', 'امسح')),
          ),
        ],
      ),
    );
    if (yes == true && mounted) Navigator.pop(context, RewardEditResult(widget.edit!, deleted: true));
  }

  @override
  Widget build(BuildContext context) {
    final p = int.tryParse(points.text);
    // one 50-point mission a day → days to save up for this reward
    final days = p == null || p < 10 ? null : (p / 50).ceil();
    return Scaffold(
      body: SafeArea(
        child: PhoneWidth(
          child: Column(
            children: [
              TopBar(editing ? tr('Edit reward', 'عدّل الجايزة') : tr('New reward', 'جايزة جديدة')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  children: [
                    Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(28)),
                        child: Text(emoji, style: const TextStyle(fontSize: 48)),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      tr('Choose an icon', 'اختار أيقونة'),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: navy),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in icons)
                          GestureDetector(
                            onTap: () => setState(() => emoji = e),
                            child: Container(
                              width: 48,
                              height: 48,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: e == emoji ? blue : line, width: e == emoji ? 2.5 : 1.5),
                              ),
                              child: Text(e, style: const TextStyle(fontSize: 24)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Field(
                      tr('Reward name', 'اسم الجايزة'),
                      name,
                      hint: tr('e.g. Ice cream date', 'مثلًا: خروجة آيس كريم'),
                      error: nameError,
                      onChanged: (_) => setState(() => nameError = null),
                    ),
                    Field(
                      tr('Points needed', 'النقط المطلوبة'),
                      points,
                      hint: 'e.g. 120',
                      keyboard: TextInputType.number,
                      formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                      help: tr('Between 10 and 5,000 points.', 'من 10 لـ 5,000 نقطة.'),
                      error: pointsError,
                      onChanged: (_) => setState(() => pointsError = null),
                    ),
                    if (days != null)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF3FC),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          tr(
                            '💡  Tip: one 50-point mission a day = this reward in about $days day${days == 1 ? '' : 's'}.',
                            '💡  نصيحة: مهمة واحدة بـ 50 نقطة كل يوم = الجايزة دي في حوالي ${days == 1 ? 'يوم' : (days == 2 ? 'يومين' : '$days أيام')}.',
                          ),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy),
                        ),
                      ),
                    if (editing && widget.edit!.custom) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline, color: red),
                          label: Text(
                            tr('Delete reward', 'امسح الجايزة'),
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: red),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: BigButton(tr('Save reward', 'احفظ الجايزة'), onTap: _save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
