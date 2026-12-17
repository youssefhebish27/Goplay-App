// The parent's other tabs:
// P-23 Reviews — missions the kids finished, waiting for a ✓. Missions come in the next part, so
//   for now it explains what will show up here.
// P-28 Rewards — the Reward Shop on the server (/rewards): see, add, change and remove rewards.
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../fun.dart';
import '../lang.dart';
import '../theme.dart';
import 'reward_screen.dart';

// ───────────────────────────── P-23 Reviews ─────────────────────────────

class ReviewsTab extends StatelessWidget {
  final List<String> kids; // first names
  const ReviewsTab({super.key, required this.kids});

  @override
  Widget build(BuildContext context) {
    final who = kids.isEmpty
        ? tr('your kids', 'أطفالك')
        : kids.length == 1
        ? kids.first
        : '${kids.take(kids.length - 1).join(', ')} ${tr('and', 'و')} ${kids.last}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
      children: [
        Text(
          tr('Reviews', 'المراجعة'),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Finished missions wait here for your ✓.', 'المهام اللي خلصت بتستناك هنا عشان توافق ✓.'),
          style: const TextStyle(fontSize: 15, color: grey),
        ),
        const SizedBox(height: 40),
        PopIn(
          child: Center(
            child: Bob(
              height: 8,
              child: Container(
                width: 150,
                height: 150,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0xFFFFF1CC), Color(0xFFFFF8E6)]),
                ),
                child: const Text('📸', style: TextStyle(fontSize: 70)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        PopIn(
          delay: 120,
          child: Text(
            tr('Nothing to review yet', 'مفيش حاجة تراجعها لسه'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: navy),
          ),
        ),
        const SizedBox(height: 8),
        PopIn(
          delay: 200,
          child: Text(
            tr(
              'When $who finish a mission, their photo shows up here. You check it, and they get their points ⭐',
              'لما $who يخلّصوا مهمة، الصورة بتاعتها بتظهر هنا. تراجعها، وياخدوا نقطهم ⭐',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: grey, height: 1.4),
          ),
        ),
        const SizedBox(height: 18),
        PopIn(
          delay: 280,
          child: Center(
            child: Chip2(
              tr('🎯 Missions come in the next update', '🎯 المهام جاية في التحديث الجاي'),
              color: amberText,
              background: amberBg,
            ),
          ),
        ),
      ],
    );
  }
}

// ───────────────────────────── P-28 Rewards ─────────────────────────────

class RewardsTab extends StatefulWidget {
  const RewardsTab({super.key});

  @override
  State<RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends State<RewardsTab> {
  List<(String, String, String, int)>? list; // id, title, emoji, points
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Api.rewards();
      if (mounted) {
        setState(() {
          list = r;
          error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.friendly);
    }
  }

  /// New (r == null) or change / remove an existing reward, with the same editor as setup (P-09).
  Future<void> _edit([(String, String, String, int)? r]) async {
    final item = r == null ? null : (RewardItem(r.$3, r.$2, r.$4, custom: true)..serverId = r.$1);
    final res = await Navigator.of(context).push<RewardEditResult>(fadeRoute(RewardEditScreen(edit: item)));
    if (res == null || !mounted) return;
    try {
      final x = res.item;
      if (res.deleted) {
        await Api.deleteReward(r!.$1);
        if (mounted) toast(context, tr('Reward removed', 'المكافأة اتشالت'), above: 12);
      } else if (r == null) {
        await Api.createReward(x.name, x.emoji, x.points);
        if (mounted) toast(context, tr('Reward added 🎁', 'المكافأة اتضافت 🎁'), above: 12);
      } else {
        await Api.updateReward(r.$1, x.name, x.emoji, x.points);
        if (mounted) toast(context, tr('Reward saved ✓', 'المكافأة اتحفظت ✓'), above: 12);
      }
      HapticFeedback.lightImpact();
      _load();
    } on ApiError catch (e) {
      if (mounted) toast(context, e.friendly, error: true, above: 12);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Rewards', 'المكافآت'),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: navy),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => _edit(),
                icon: const Icon(Icons.add_rounded),
                label: Text(tr('New', 'جديدة'), style: const TextStyle(fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            tr('What your kids can buy with their points.', 'اللي أطفالك يقدروا يشتروه بنقطهم.'),
            style: const TextStyle(fontSize: 15, color: grey),
          ),
          const SizedBox(height: 18),
          if (error != null && l == null)
            Center(
              child: Column(
                children: [
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: navy),
                  ),
                  TextButton(onPressed: _load, child: Text(tr('Try again', 'جرّب تاني'))),
                ],
              ),
            )
          else if (l == null)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (l.isEmpty)
            PopIn(
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                child: Column(
                  children: [
                    const Text('🎁', style: TextStyle(fontSize: 54)),
                    const SizedBox(height: 8),
                    Text(
                      tr('No rewards yet', 'مفيش مكافآت لسه'),
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: navy),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(
                        'Add things your kids would love: a movie night, pizza, a park trip…',
                        'ضيف حاجات أطفالك يحبوها: سهرة فيلم، بيتزا، خروجة…',
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: grey),
                    ),
                  ],
                ),
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisExtent: 158,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: l.length,
              itemBuilder: (_, i) {
                final r = l[i];
                return PopIn(
                  delay: 50 * i,
                  child: Pressable(
                    onTap: () => _edit(r),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: const [BoxShadow(color: Color(0x0D0B1B3F), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.$3, style: const TextStyle(fontSize: 34)),
                          const Spacer(),
                          Text(
                            known(r.$2),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              color: navy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: amberBg, borderRadius: BorderRadius.circular(10)),
                                child: Text(
                                  '⭐ ${r.$4}',
                                  style: const TextStyle(fontWeight: FontWeight.w900, color: amberText),
                                ),
                              ),
                              const Spacer(),
                              const Icon(Icons.edit_outlined, size: 18, color: grey),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
