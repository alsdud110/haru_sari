import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../app.dart';
import '../data/cheers.dart';
import '../data/models.dart';
import '../data/rewards.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'parcel.dart';
import 'records.dart';
import 'room/minimi_cheer.dart';
import 'room/room_painter.dart';
import 'routines.dart';
import 'settings.dart';
import 'text_motion.dart';
import 'ambience.dart';
import '../data/season.dart';
import 'shell.dart';
import 'routine_icon.dart';
import 'widgets.dart';
import 'xmas_notice.dart' show showXmasAttendance;

export '../theme/tokens.dart' show keepWords; // 예전부터 이 파일에서 가져다 쓰던 곳을 위해

/// 달성률에 따라 고르는 부드러운 한마디. 실패라는 말은 쓰지 않는다. 문장마다 줄을 바꾼다.
/// 같은 상태라도 날마다([day], cheers.dart 의 dayNumber) 다른 문장이 나온다.
String gentleLine(int done, int total, {int day = 0}) {
  if (total == 0) return '';
  return keepWords(switch (done) {
    0 => cheerOf(gentleNone, day),
    _ when done == total => cheerOf(gentleAll, day),
    _ when done / total >= RewardRules.threshold => cheerOf(gentleEnough, day),
    _ => cheerOf(gentleSome, day).replaceAll('{n}', '$done'),
  });
}

class TodayScreen extends StatefulWidget {
  const TodayScreen({super.key});
  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  /// 한 번에 기록하기 모드에서 고른 루틴
  Set<String>? _batch;

  /// 시간이 아직 안 된 루틴을 체크할 때 한 번 묻는다. 했다고 하면 true.
  Future<bool> _confirmEarly(List<Routine> early) async {
    final r = early.first;
    final ok = await showAppDialog<bool>(
      context,
      builder: (ctx) => AlertDialog(
        title: const Text('아직 루틴 시간 전이에요'),
        content: Text(
          early.length == 1
              ? '‘${r.name}’${josa(r.name, '은', '는')} ${formatMinute(r.minuteOfDay)}에 하기로 했어요.\n벌써 했다면 완료로 기록할게요.'
              : '‘${r.name}’ 외 ${early.length - 1}개는 아직 시간 전이에요.\n벌써 했다면 완료로 기록할게요.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('아직이에요')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('했어요', style: TextStyle(color: AppColors.primaryInk)),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _after(DailyReward? r) {
    if (!mounted) return;
    final s = AppScope.read(context);
    final badges = s.takePendingBadges();
    final xmas = s.takeXmasBonus();
    // 하루 보상 → 크리스마스 출석 → 새 배지 차례로
    Future<void> notes() async {
      if (xmas && mounted) await showXmasAttendance(context);
      if (mounted) showNewBadges(context, badges);
    }

    if (r != null) {
      HapticFeedback.mediumImpact();
      showRewardSheet(context, r).then((_) => notes());
    } else {
      notes();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final log = s.todayLog;
    final list = s.todayRoutines;
    final t = Theme.of(context).textTheme;
    final batching = _batch != null;
    final pending = list.where((r) => !log.completed.contains(r.id)).toList();

    return Scaffold(
      body: Stack(
        children: [
          // 시간대 하늘색과 크리스마스 기간의 눈은 맨 위에 깔리고, 글과 버튼은 그 위에 놓인다
          Positioned(left: 0, right: 0, top: 0, child: SkyBackdrop(phase: DayPhase.of(s.now))),
          if (XmasSeason.isOn(s.now)) const Positioned(left: 0, right: 0, top: 0, height: 340, child: SnowFall()),
          SafeArea(
            bottom: false,
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Space.gutter, Space.lg, Space.gutter, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Reveal(
                          index: 0,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  DateFormat('M월 d일 EEEE', 'ko_KR').format(s.today),
                                  style: t.bodyMedium?.copyWith(color: AppColors.textMuted),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: Space.sm),
                              const LevelChip(),
                              const SizedBox(width: Space.sm),
                              const CoinChip(),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.xs),
                        Reveal(
                          index: 1,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  '${s.profile.name.isEmpty ? '나' : s.profile.name}의 오늘',
                                  style: t.headlineMedium,
                                ),
                              ),
                              // 아래 달성률 링(104)과 가운데를 맞춘다
                              SizedBox(
                                width: 104,
                                child: Center(
                                  child: _Buddy(done: log.done, total: log.total),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Space.md),
                        Reveal(
                          index: 2,
                          child: _Summary(done: log.done, total: log.total, rewarded: log.rewarded),
                        ),
                        const SizedBox(height: Space.xl),
                        const ParcelEntry(),
                        if (list.isNotEmpty)
                          Row(
                            children: [
                              Text(batching ? '완료한 것을 골라주세요' : '오늘의 루틴', style: t.titleMedium),
                              const Spacer(),
                              if (pending.length > 1 || batching)
                                TextButton(
                                  onPressed: () => setState(() => _batch = batching ? null : <String>{}),
                                  child: Text(batching ? '취소' : '한 번에 기록하기'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                if (list.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyHint(
                      emoji: s.routines.isEmpty ? '🌱' : '☕',
                      title: s.routines.isEmpty ? '아직 기록할 루틴이 없어요' : '오늘은 쉬어가는 날이에요',
                      body: s.routines.isEmpty ? '물 한 잔 마시기처럼 아주 작은 것부터 시작해봐요' : '오늘 요일에 정해둔 루틴이 없어요. 편하게 보내세요.',
                      action: OutlinedButton(onPressed: () => addRoutineFlow(context), child: const Text('루틴 추가하기')),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Space.gutter, Space.sm, Space.gutter, 0),
                    sliver: SliverList.separated(
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
                      itemBuilder: (context, i) {
                        final r = list[i];
                        final done = log.completed.contains(r.id);
                        if (batching) {
                          return _RoutineRow(
                            routine: r,
                            done: done,
                            selectable: !done,
                            selected: _batch!.contains(r.id),
                            onTap: done
                                ? null
                                : () => setState(() {
                                    if (!_batch!.remove(r.id)) _batch!.add(r.id);
                                  }),
                          );
                        }
                        return _RoutineRow(
                          routine: r,
                          done: done,
                          onTap: () async {
                            if (!done && s.isBeforeTime(r) && !await _confirmEarly([r])) return;
                            done ? HapticFeedback.selectionClick() : HapticFeedback.lightImpact();
                            _after(s.toggle(r.id));
                          },
                        );
                      },
                    ),
                  ),
                if (list.isNotEmpty && !batching)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(Space.gutter, Space.md, Space.gutter, 0),
                    sliver: SliverToBoxAdapter(
                      child: OutlinedButton.icon(
                        onPressed: () => addRoutineFlow(context),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('루틴 추가하기'),
                      ),
                    ),
                  ),
                if (!batching)
                  const SliverPadding(
                    padding: EdgeInsets.fromLTRB(Space.gutter, Space.xl, Space.gutter, 120),
                    sliver: SliverToBoxAdapter(child: _Shortcuts()),
                  )
                else
                  const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          ),
        ],
      ),
      bottomSheet: batching
          ? SafeArea(
              child: Container(
                color: AppColors.background,
                padding: const EdgeInsets.fromLTRB(Space.gutter, Space.sm, Space.gutter, Space.md),
                child: FilledButton(
                  onPressed: _batch!.isEmpty
                      ? null
                      : () async {
                          final early = list.where((r) => _batch!.contains(r.id) && s.isBeforeTime(r)).toList();
                          if (early.isNotEmpty && !await _confirmEarly(early)) return;
                          final reward = s.completeMany(_batch!);
                          setState(() => _batch = null);
                          _after(reward);
                        },
                  child: Text(_batch!.isEmpty ? '완료한 루틴을 골라주세요' : '${_batch!.length}개 완료로 기록'),
                ),
              ),
            )
          : null,
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.done, required this.total, required this.rewarded});
  final int done;
  final int total;
  final bool rewarded;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = AppScope.of(context);
    final rate = total == 0 ? 0.0 : done / total;
    final need = (total * RewardRules.threshold).ceil();
    // 면 없이 종이 위에 바로 놓는다: 격려 한마디가 화면의 주인공, 링은 그 옆에서 받친다.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 지금 상황에 맞는 문장 몇 개를 번갈아 보여 준다 (오늘의 문장이 먼저)
                  WordRotator(
                    lines: total == 0
                        ? const ['오늘은 기록할 루틴이 없어요']
                        : {for (var k = 0; k < 3; k++) gentleLine(done, total, day: dayNumber(s.today) + k)}.toList(),
                    // 한 문장이 한 줄에 안 들어가는 좁은 화면에서는 줄을 더 나누지 않고 글자를 줄인다.
                    builder: (line) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        line,
                        style: t.titleLarge?.copyWith(fontWeight: FontWeight.w400).cheer,
                        softWrap: false,
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.sm),
                  if (total > 0 && !rewarded) Text('$need개를 마치면 경험치와 코인을 받아요', style: t.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: Space.lg),
            ProgressRing(
              value: rate,
              size: 104,
              child: total == 0
                  ? Text('–', style: t.titleLarge?.copyWith(color: AppColors.textMuted))
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$done/$total', style: t.titleLarge),
                        Text('${(rate * 100).round()}%', style: t.bodySmall),
                      ],
                    ),
            ),
          ],
        ),
        if (rewarded) ...[
          const SizedBox(height: Space.md),
          Row(
            children: [
              const Icon(Icons.check_circle_rounded, size: 18, color: AppColors.sage),
              const SizedBox(width: Space.xs),
              Expanded(
                child: Text('오늘의 보상을 받았어요', style: t.bodyMedium?.copyWith(color: AppColors.sageInk)),
              ),
              TextButton(
                onPressed: () {
                  final r = s.todayReward;
                  if (r != null) showRewardSheet(context, r);
                },
                child: const Text('보상 확인'),
              ),
            ],
          ),
        ],
        const SizedBox(height: Space.lg),
        const XpBar(),
      ],
    );
  }
}

class _RoutineRow extends StatefulWidget {
  const _RoutineRow({
    required this.routine,
    required this.done,
    required this.onTap,
    this.selectable = false,
    this.selected = false,
  });
  final Routine routine;
  final bool done;
  final VoidCallback? onTap;
  final bool selectable;
  final bool selected;

  @override
  State<_RoutineRow> createState() => _RoutineRowState();
}

class _RoutineRowState extends State<_RoutineRow> {
  /// 누르고 있는 동안 카드가 살짝 눌린다
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final _RoutineRow(:routine, :done, :onTap, :selectable, :selected) = widget;
    final t = Theme.of(context).textTheme;
    final highlight = selectable ? selected : done;
    final sub = [formatMinute(routine.minuteOfDay), if (routine.memo.isNotEmpty) routine.memo].join(' · ');
    return Semantics(
      button: true,
      checked: done || selected,
      label: '${routine.name}, $sub',
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: Motion.normal,
          curve: Motion.curve,
          decoration: BoxDecoration(
            // 마친 루틴은 종이 속으로 물러나고, 남은 것만 흰 쪽지로 떠 있다
            color: done ? Colors.transparent : AppColors.surface,
            borderRadius: BorderRadius.circular(Radii.md),
            border: Border.all(color: selectable && selected ? AppColors.text : Colors.transparent, width: 1.5),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: onTap,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.lg, vertical: Space.md),
                child: Row(
                  children: [
                    RoutineIcon(routine.emoji),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          UnderlineDraw(
                            on: done,
                            child: Text(
                              routine.name,
                              style: t.titleMedium?.copyWith(color: done ? AppColors.textMuted : AppColors.text),
                            ),
                          ),
                          Text(sub, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    // 체크하면 동그라미에서 픽셀 별이 톡 터진다 (고르기 모드는 빼고)
                    _Sparkle(
                      active: done && !selectable,
                      child: SpringPop(
                        active: highlight,
                        child: Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: highlight ? AppColors.sage : Colors.transparent,
                            border: Border.all(
                              color: highlight ? Colors.transparent : (done ? AppColors.sage : AppColors.line),
                              width: 2,
                            ),
                          ),
                          child: (highlight || done)
                              ? Icon(Icons.check_rounded, size: 20, color: highlight ? AppColors.text : AppColors.sage)
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 기록 돌아보기 · 미니미 방 · 오늘의 한마디
class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('기록 돌아보기', style: t.titleMedium),
        const SizedBox(height: Space.sm),
        Wrap(
          spacing: Space.sm,
          children: [
            for (final (label, range) in [
              ('오늘', RecordRange.day),
              ('이번 주', RecordRange.week),
              ('이번 달', RecordRange.month),
            ])
              ActionChip(
                label: Text(label),
                backgroundColor: AppColors.surface,
                side: BorderSide(color: AppColors.line),
                onPressed: () => HomeShell.openRecords(context, range),
              ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            Expanded(
              child: _ShortcutCard(
                label: '미니미 방 보기',
                onTap: () => HomeShell.goTo(context, HomeShell.room),
                child: MinimiView(profile: s.profile, width: 44),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: _ShortcutCard(
                label: '오늘의 한마디',
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EncouragementScreen())),
                child: const RoutineIcon('💌', size: 48),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ShortcutCard extends StatelessWidget {
  const _ShortcutCard({required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(Radii.md),
    child: InkWell(
      borderRadius: BorderRadius.circular(Radii.md),
      onTap: onTap,
      // 큰 글씨에서는 칸이 글자만큼 늘어난다
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 112),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 56, child: Center(child: child)),
              const SizedBox(height: Space.sm),
              Text(label, style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 오늘의 한마디 (격려 메시지 화면)
class EncouragementScreen extends StatelessWidget {
  const EncouragementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final log = s.todayLog;
    final t = Theme.of(context).textTheme;
    // 본문은 문장마다 줄을 바꾼다. 제목·본문 모두 낱말 중간에서는 끊지 않는다 (keepWords).
    // 오늘의 상태에 맞는 묶음에서, 날마다 다른 문장을 고른다 (cheers.dart).
    final (title, body) = cheerOf(switch (log) {
      _ when log.total == 0 => cheerRest,
      _ when log.done == log.total => cheerAll,
      _ when log.rewarded => cheerEnough,
      _ => cheerAnyway,
    }, dayNumber(s.today));
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.gutter),
          child: Column(
            children: [
              const Spacer(),
              Reveal(index: 0, child: MinimiView(profile: s.profile, happy: true, width: 120)),
              const SizedBox(height: Space.xl),
              Reveal(
                index: 1,
                child: Typewriter(title, style: t.headlineMedium?.cheer, textAlign: TextAlign.center),
              ),
              const SizedBox(height: Space.md),
              Reveal(
                index: 2,
                child: Text(
                  keepWords(body),
                  style: t.bodyLarge?.copyWith(color: AppColors.textMuted).cheer,
                  textAlign: TextAlign.center,
                ),
              ),
              if (log.total > 0) ...[
                const SizedBox(height: Space.xl),
                Reveal(
                  index: 3,
                  child: Panel(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('오늘 완료한 루틴', style: t.bodyMedium),
                        const SizedBox(width: Space.md),
                        Text('${log.done} / ${log.total}', style: t.titleMedium),
                      ],
                    ),
                  ),
                ),
              ],
              const Spacer(),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('홈으로 돌아가기')),
              const SizedBox(height: Space.lg),
            ],
          ),
        ),
      ),
    );
  }
}

/// 하루 보상 시트. 레벨업이면 시트를 닫을 때 레벨 달성 축하 창이 이어서 뜬다.
Future<void> showRewardSheet(BuildContext context, DailyReward r) async {
  final s = AppScope.read(context);
  final (title, line) = cheerOf(r.perfect ? rewardAll : rewardEnough, dayNumber(s.today));
  await showAppSheet<void>(
    context,
    showDragHandle: false,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      return SafeArea(
        // 눕힌 화면처럼 높이가 모자라면 세로로 넘겨 본다
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(Space.gutter, Space.xl, Space.gutter, Space.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Reveal(index: 0, child: MinimiView(profile: s.profile, happy: true)),
              const SizedBox(height: Space.lg),
              Reveal(
                index: 1,
                child: Text(title, style: t.titleLarge?.cheer, textAlign: TextAlign.center),
              ),
              const SizedBox(height: Space.xs),
              Reveal(
                index: 2,
                child: Text(line, style: t.bodyMedium?.copyWith(color: AppColors.textMuted).cheer),
              ),
              const SizedBox(height: Space.md),
              Reveal(
                index: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    StatChip.count(
                      icon: Icons.eco_rounded,
                      count: r.xp,
                      from: 0,
                      format: (n) => '+$n XP',
                      color: AppColors.sage,
                      bg: AppColors.sageSoft,
                    ),
                    const SizedBox(width: Space.sm),
                    StatChip.count(
                      icon: Icons.circle,
                      count: r.coins,
                      from: 0,
                      format: (n) => '+$n 코인',
                      color: AppColors.coin,
                      bg: AppColors.coinSoft,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.xl),
              if (r.leveledUp)
                FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('레벨 달성 확인하기'))
              else
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    HomeShell.goTo(context, HomeShell.room);
                  },
                  child: const Text('방 꾸미러 가기'),
                ),
              const SizedBox(height: Space.sm),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('닫기')),
            ],
          ),
        ),
      );
    },
  );
  if (r.leveledUp && context.mounted) await showLevelUp(context, r);
}

/// 레벨 달성 모달: 새로 열린 아이템과 보너스 코인.
Future<void> showLevelUp(BuildContext context, DailyReward r) {
  final s = AppScope.read(context);
  final unlocked = [for (var l = r.newLevel - r.levelsGained + 1; l <= r.newLevel; l++) ...s.unlockedAt(l)];
  // 미니미 상점이면 true
  final shops = [
    if (unlocked.isEmpty || unlocked.any((i) => i.isFurniture)) false,
    if (unlocked.any((i) => !i.isFurniture)) true,
  ];
  HapticFeedback.heavyImpact();
  return showAppDialog<void>(
    context,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      return Stack(
        fit: StackFit.expand,
        children: [
          Dialog(
            backgroundColor: AppColors.background,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(Space.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PopIn(child: MinimiView(profile: s.profile, happy: true, width: 80)),
                  const SizedBox(height: Space.sm),
                  Reveal(
                    index: 0,
                    child: SplitLetters('레벨 업!', style: t.titleLarge?.copyWith(color: AppColors.primaryInk).cheer),
                  ),
                  PopIn(
                    delay: const Duration(milliseconds: 200),
                    child: Text('Lv.${r.newLevel}', style: t.headlineMedium?.copyWith(fontSize: 48)),
                  ),
                  const SizedBox(height: Space.xs),
                  Reveal(
                    index: 2,
                    child: Text('꾸준히 쌓인 하루가 새로운 단계에 닿았어요', style: t.bodyMedium, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: Space.lg),
                  Reveal(
                    index: 3,
                    child: StatChip.count(
                      icon: Icons.circle,
                      count: RewardRules.levelUpCoins * r.levelsGained,
                      from: 0,
                      format: (n) => '보너스 +$n 코인',
                      color: AppColors.coin,
                      bg: AppColors.coinSoft,
                    ),
                  ),
                  if (unlocked.isNotEmpty) ...[
                    const SizedBox(height: Space.lg),
                    Text('새 아이템 ${unlocked.length}개가 열렸어요', style: t.bodySmall),
                    const SizedBox(height: Space.sm),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: Space.md,
                      runSpacing: Space.sm,
                      children: [
                        // 다 보여 주면 창이 가득 차서 세 개만 맛보기로. 나머지는 상점에서 본다
                        for (final (n, i) in unlocked.take(3).indexed)
                          BlurReveal(
                            delay: Duration(milliseconds: 500 + 180 * n),
                            child: SizedBox(
                              width: 76,
                              child: Column(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(Radii.md),
                                    ),
                                    child: ItemThumb(i, size: 64, minimi: s.profile.minimi),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(i.name, style: t.bodySmall, textAlign: TextAlign.center, maxLines: 2),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: Space.xl),
                  // 새로 열린 것에 맞춰 가구 상점·미니미 상점으로 (아무것도 안 열렸으면 가구 상점)
                  Row(
                    children: [
                      for (final minimi in shops) ...[
                        if (minimi != shops.first) const SizedBox(width: Space.sm),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              HomeShell.openShop(context, minimi: minimi);
                            },
                            child: Text(minimi ? '미니미 상점' : '가구 상점'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('닫기')),
                ],
              ),
            ),
          ),
          const Confetti(),
        ],
      );
    },
  );
}

/// 오늘 화면의 미니미. 루틴을 체크하거나 톡 치면 기뻐하는 모습 다섯 가지 중 하나를 랜덤으로 보이고,
/// 아직 하나도 안 했으면 꾸벅꾸벅 졸고(zZ), 다 하면 웃으며 들썩인다.
class _Buddy extends StatefulWidget {
  const _Buddy({required this.done, required this.total});
  final int done;
  final int total;

  @override
  State<_Buddy> createState() => _BuddyState();
}

class _BuddyState extends State<_Buddy> with TickerProviderStateMixin {
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  // 졸기·들썩이기용 시계. 계속 돌지 않고 몇 번만 돈 뒤 쉰다 (상태가 바뀌면 다시)
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat(count: 3);
  static final _rnd = math.Random();
  Cheer _how = Cheer.hearts;

  /// 기뻐하기 ('동작 줄이기'면 말풍선만)
  void _cheer() {
    setState(() => _how = _how.next(_rnd));
    _hop.forward(from: 0);
  }

  @override
  void didUpdateWidget(_Buddy old) {
    super.didUpdateWidget(old);
    if (widget.done > old.done) _cheer();
    if (widget.done != old.done) _loop.repeat(count: 3);
  }

  @override
  void dispose() {
    _hop.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sleepy = widget.total > 0 && widget.done == 0;
    final allDone = widget.total > 0 && widget.done == widget.total;
    final still = AppMotion.reduced(context);
    return Semantics(
      label: allDone
          ? '미니미가 기뻐해요'
          : sleepy
          ? '미니미가 졸고 있어요'
          : '미니미',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _cheer,
        child: SizedBox(
          width: 64,
          height: 76,
          child: AnimatedBuilder(
            animation: Listenable.merge([_hop, _loop]),
            builder: (context, _) {
              final h = _hop.value, l = _loop.isAnimating ? _loop.value : 0.25;
              final cheering = h > 0 && h < 1;
              final (sway, jump) = cheering && !still ? _how.motion(h) : (0.0, 0.0);
              // 빙글: 세로축으로 한 바퀴
              final spin = cheering && !still && _how == Cheer.spin ? h * 2 * math.pi : 0.0;
              final bounce = allDone && !still ? (math.sin(l * 2 * math.pi * 2)).abs() * 3 : 0.0;
              final nod = sleepy && !still ? math.sin(l * 2 * math.pi) * 0.05 : 0.0;
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Transform.translate(
                    offset: Offset(sway, -jump - bounce),
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.rotationY(spin),
                      child: Transform.rotate(
                        angle: nod,
                        alignment: Alignment.bottomCenter,
                        child: MinimiView(profile: s.profile, happy: allDone || cheering, width: 58),
                      ),
                    ),
                  ),
                  // 기뻐하는 말풍선이 살짝 떠올랐다 사라진다
                  if (cheering)
                    Positioned(
                      top: -16 - 8 * h,
                      right: -14,
                      child: Opacity(
                        opacity: h < 0.75 ? 1 : ((1 - h) / 0.25).clamp(0.0, 1.0),
                        child: MinimiBubbleIcon(_how.bubble),
                      ),
                    ),
                  if (sleepy)
                    for (var i = 0; i < 2; i++)
                      () {
                        // 쉬는 동안·'동작 줄이기'면 zZ 가 제자리에 떠 있다
                        final p = _loop.isAnimating && !still ? (l + i * 0.5) % 1 : 0.5;
                        return Positioned(
                          top: 6 - 18 * p,
                          right: -4 + 10 * p + i * 4,
                          child: Opacity(
                            opacity: math.sin(p * math.pi),
                            child: Text(
                              i == 0 ? 'z' : 'Z',
                              style: TextStyle(
                                fontSize: 13 + 4.0 * i,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryInk,
                              ),
                            ),
                          ),
                        );
                      }(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// [active]가 켜지는 순간 [child] 둘레로 픽셀 별 여섯 개가 터져 흩어진다. 처음 그릴 때는 터지지 않는다.
class _Sparkle extends StatefulWidget {
  const _Sparkle({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_Sparkle> createState() => _SparkleState();
}

class _SparkleState extends State<_Sparkle> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didUpdateWidget(_Sparkle old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !AppMotion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      widget.child,
      IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => _c.isAnimating
              ? CustomPaint(size: const Size(32, 32), painter: _SparklePainter(_c.value))
              : const SizedBox(width: 32, height: 32),
        ),
      ),
    ],
  );
}

class _SparklePainter extends CustomPainter {
  _SparklePainter(this.v);
  final double v;
  static const _colors = [AppColors.primary, AppColors.coin, AppColors.sage];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final ease = Curves.easeOutCubic.transform(v);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 - math.pi / 2;
      final d = 14 + 14 * ease;
      final p = c + Offset(math.cos(a), math.sin(a)) * d;
      final s = (3 * (1 - v)).clamp(1.0, 3.0).roundToDouble();
      final paint = Paint()..color = _colors[i % 3].withValues(alpha: 1 - v);
      // 십자 모양 픽셀 별
      canvas.drawRect(Rect.fromCenter(center: p, width: s * 3, height: s), paint);
      canvas.drawRect(Rect.fromCenter(center: p, width: s, height: s * 3), paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.v != v;
}
