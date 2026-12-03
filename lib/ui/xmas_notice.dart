import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/catalog.dart';
import '../data/models.dart' show dateKey;
import '../data/season.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'text_motion.dart';
import 'room/room_painter.dart' show ItemThumb, MinimiView;
import 'widgets.dart' show StatChip;
import 'room/room_screen.dart' show ShopScreen;

/// 홈 위에 씌운다. 계정마다 한 번씩: 열리기 7일·5일·3일 전 사전 알림, 기간 중 시작 안내, 마감 3일 전부터 마감 알림.
/// 다른 팝업(업데이트·초대)이 떠 있으면 닫힐 때까지 기다린다.
class XmasNotice extends StatefulWidget {
  const XmasNotice({super.key, required this.child});
  final Widget child;

  @override
  State<XmasNotice> createState() => _XmasNoticeState();
}

class _XmasNoticeState extends State<XmasNotice> {
  Timer? _timer;
  var _tries = 0;

  @override
  void initState() {
    super.initState();
    // 홈이 자리 잡고 다른 팝업이 먼저 뜰 틈을 준 뒤, 맨 위가 홈일 때 띄운다
    _timer = Timer.periodic(const Duration(milliseconds: 1200), (_) => _tryShow());
  }

  void _tryShow() {
    if (!mounted || ++_tries > 60) return _stop();
    final s = AppScope.read(context);
    final id = s.xmasNotice;
    if (id == null) return _stop();
    if (ModalRoute.of(context)?.isCurrent == false || s.sync?.pulling.value == true) return; // 다른 팝업, 서버에서 받는 중
    _stop();
    s.markNotice(id);
    id.startsWith('xmas_soon') ? _showSoon() : _show(id == 'xmas_last');
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _show(bool lastCall) async {
    final s = AppScope.read(context);
    final go = await showAppDialog<bool>(
      context,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(lastCall ? '⏰ 크리스마스 한정 판매가\n곧 끝나요!' : '🎄 크리스마스 한정 상품이\n들어왔어요!', style: t.titleLarge),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (n, id) in ['decor_xmas_tree', 'outfit_santa', 'fireplace'].indexed)
                    BlurReveal(
                      delay: Duration(milliseconds: 120 * n),
                      child: ItemThumb(itemById(id)!, size: 72, minimi: s.profile.minimi),
                    ),
                ],
              ),
              const SizedBox(height: Space.md),
              if (lastCall)
                MarkerText(
                  '1월 10일이 지나면 상점에서 사라져요 (${XmasSeason.dDay(s.now)})!\n'
                  '갖고 싶던 아이템이 있다면\n지금 데려가세요!',
                  marks: [XmasSeason.dDay(s.now)],
                )
              else ...[
                Text('트리, 벽난로, 산타 옷까지!\n${xmasItems.length}가지 크리스마스 아이템을 만나 보세요 ✨'),
                const SizedBox(height: Space.xs),
                const MarkerText('1월 10일까지만 살 수 있고,\n그 뒤엔 상점에서 사라져요!', marks: ['1월 10일까지만']),
                const SizedBox(height: Space.xs),
                const Text('루틴을 꾸준히 해서\n레벨을 올리고 코인을 모아 보세요!'),
              ],
              const SizedBox(height: Space.sm),
              Text(
                '🎁 기간 동안 루틴을 하나라도 체크하면\n매일 출석 보상 ${XmasSeason.bonusCoins}코인!',
                style: t.bodySmall?.copyWith(color: AppColors.primaryInk),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('나중에')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(lastCall ? '상점 가기' : '구경하러 가기!', style: const TextStyle(color: AppColors.primaryInk)),
            ),
          ],
        );
      },
    );
    if (go == true && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen(initial: ShopCategory.xmas)));
    }
  }

  /// 열리기 전 사전 알림: 상점은 아직 안 열렸으니 미리 루틴으로 레벨·코인을 모으자고 한다.
  Future<void> _showSoon() {
    final s = AppScope.read(context);
    return showAppDialog<void>(
      context,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text('🎄 ${XmasSeason.daysToStart(s.now)}일 후면\n크리스마스 상점이 열려요!', style: t.titleLarge),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final id in ['decor_xmas_tree', 'outfit_reindeer', 'decor_sleigh'])
                    ItemThumb(itemById(id)!, size: 72, minimi: s.profile.minimi),
                ],
              ),
              const SizedBox(height: Space.md),
              MarkerText('12월 10일부터 1월 10일까지\n크리스마스 한정 아이템 ${xmasItems.length}가지가 찾아와요!', marks: const ['12월 10일']),
              const SizedBox(height: Space.xs),
              const MarkerText(
                '레벨 5만 되면 전부 살 수 있어요!\n지금부터 루틴 챙기면서\n레벨이랑 코인을 미리 모아 둬요 💪',
                marks: ['레벨 5'],
                delay: Duration(milliseconds: 650),
              ),
              const SizedBox(height: Space.sm),
              Text(
                '🎁 기간 동안 루틴을 하나라도 체크하면\n매일 출석 보상 ${XmasSeason.bonusCoins}코인!',
                style: t.bodySmall?.copyWith(color: AppColors.primaryInk),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('기대할게요!', style: TextStyle(color: AppColors.primaryInk)),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 크리스마스 출석 보상 팝업: 받은 코인과 기간 전체의 출석 도장.
Future<void> showXmasAttendance(BuildContext context) {
  final s = AppScope.read(context);
  final days = s.profile.xmasDays;
  // 기간의 날들 (12/10 ~ 1/10)
  final all = [
    for (var d = DateTime(2026, 12, 10); !d.isAfter(DateTime(2027, 1, 10)); d = d.add(const Duration(days: 1))) d,
  ];
  HapticFeedback.mediumImpact();
  return showAppDialog<void>(
    context,
    builder: (ctx) {
      final t = Theme.of(ctx).textTheme;
      return Dialog(
        backgroundColor: AppColors.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.lg)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ItemThumb(itemById('decor_xmas_tree')!, size: 64),
                  MinimiView(profile: s.profile, happy: true, width: 72),
                  ItemThumb(itemById('decor_gifts')!, size: 52),
                ],
              ),
              const SizedBox(height: Space.md),
              SplitLetters('🎄 크리스마스 출석 완료!', style: t.titleLarge),
              const SizedBox(height: Space.xs),
              Text(
                '오늘도 하루를 챙겼어요!\n${days.length}일째 출석이에요 🎉',
                style: t.bodyMedium?.copyWith(color: AppColors.textMuted),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.md),
              StatChip.count(
                icon: Icons.circle,
                count: XmasSeason.bonusCoins,
                from: 0,
                format: (n) => '+$n 코인',
                color: AppColors.coin,
                bg: AppColors.coinSoft,
              ),
              const SizedBox(height: Space.lg),
              // 출석 도장: 기간의 날마다 한 칸, 출석한 날은 채운다
              Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final d in all)
                    Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: days.contains(dateKey(d)) ? AppColors.primary : AppColors.surface,
                        border: Border.all(color: dateKey(d) == s.todayKey ? AppColors.primaryInk : AppColors.line),
                      ),
                      child: days.contains(dateKey(d)) && d.day == 25 && d.month == 12
                          ? const Text('★', style: TextStyle(fontSize: 10, color: Colors.white))
                          : null,
                    ),
                ],
              ),
              const SizedBox(height: Space.sm),
              Text(
                '지금까지 출석 보상 ${days.length * XmasSeason.bonusCoins}코인!\n1월 10일까지 매일 받을 수 있어요',
                style: t.bodySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.lg),
              FilledButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const ShopScreen(initial: ShopCategory.xmas)));
                },
                child: const Text('한정 상점 구경하기'),
              ),
              const SizedBox(height: Space.sm),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('닫기')),
            ],
          ),
        ),
      );
    },
  );
}
