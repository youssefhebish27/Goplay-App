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
  RewardItem('🍕', 'Pick dinner tonight', 50, selected: true),
  RewardItem('🎬', 'Family Movie Night', 100, selected: true),
  RewardItem('🍪', 'Favorite Snack', 30),
  RewardItem('⚽', 'Outdoor Activity', 80, selected: true),
  RewardItem('🎲', 'Board Game Time', 60),
  RewardItem('🧸', 'Small Toy Surprise', 150),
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

  /// Picked → saved (new or changed) · not picked or deleted → removed from the server.
  Future<void> _save() async {
    setState(() => busy = true);
    try {
      await Future.wait([
        for (final r in rewards)
          if (r.selected && r.serverId == null)
            Api.createReward(r.name, r.emoji, r.points).then((id) => r.serverId = id)
          else if (r.selected)
            Api.updateReward(r.serverId!, r.name, r.emoji, r.points)
          else if (r.serverId != null)
            Api.deleteReward(r.serverId!).then((_) => r.serverId = null),
        for (final r in removed)
          if (r.serverId != null) Api.deleteReward(r.serverId!),
      ]);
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
    toast(context, result.deleted ? 'Reward deleted' : (edit == null ? 'Reward added' : 'Reward saved'));
  }

  @override
  Widget build(BuildContext context) {
    final n = rewards.where((r) => r.selected).length;
    final wide = isWide(context);
    final continueButton = BigButton(
      n == 0 ? 'Continue without rewards' : 'Continue · $n selected',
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
                  'Reward Shop',
                  onBack: () => goTo(context, const RulesScreen()),
                  end: Setup.draft.fromHome ? CloseSquareButton(onTap: () => leaveSetup(context)) : null,
                ),
                const StepBar(3),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                    children: [
                      const Text(
                        'Set up your Reward Shop',
                        style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: navy),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Choose rewards your kids can buy with points.',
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
                            Expanded(child: BigButton('+ Add custom reward', outlined: true, onTap: () => _open())),
                            const SizedBox(width: 12),
                            Expanded(child: continueButton),
                          ],
                        )
                      : Column(
                          children: [
                            BigButton('+ Add custom reward', outlined: true, onTap: () => _open()),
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
                    padding: const EdgeInsets.only(right: 4),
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
                r.name,
                maxLines: 2, // "Pick dinner tonight" fits on two lines instead of being cut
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
                      '⭐ ${r.points}',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: navy),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: onEdit,
                    tooltip: 'Edit reward',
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

  late final name = TextEditingController(text: widget.edit?.name ?? '');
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
      nameError = n.length < 2 || n.length > 40 ? 'Give the reward a name (2–40 characters)' : null;
      pointsError = p < 10 || p > 5000 ? 'Points must be between 10 and 5,000' : null;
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
        title: const Text(
          'Delete this reward?',
          style: TextStyle(fontWeight: FontWeight.w900, color: navy),
        ),
        content: Text('"${widget.edit!.name}" leaves the shop.', style: const TextStyle(fontSize: 15, color: grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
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
              TopBar(editing ? 'Edit reward' : 'New reward'),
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
                    const Text(
                      'Choose an icon',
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
                      'Reward name',
                      name,
                      hint: 'e.g. Ice cream date',
                      error: nameError,
                      onChanged: (_) => setState(() => nameError = null),
                    ),
                    Field(
                      'Points needed',
                      points,
                      hint: 'e.g. 120',
                      keyboard: TextInputType.number,
                      formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                      help: 'Between 10 and 5,000 points.',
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
                          '💡  Tip: one 50-point mission a day = this reward in about $days day${days == 1 ? '' : 's'}.',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: navy),
                        ),
                      ),
                    if (editing && widget.edit!.custom) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: TextButton.icon(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline, color: red),
                          label: const Text(
                            'Delete reward',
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
                child: BigButton('Save reward', onTap: _save),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
