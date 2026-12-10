import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../app.dart';
import '../data/sync.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'widgets.dart' show StatChip;

/// 홈 위에 씌운다. 서버가 만들어 둔 선물(크리스마스 선물, 레벨 다시 계산, 이벤트 선물)을 팝업으로 보여 주고,
/// [받기]를 누르면 그때 서버가 코인을 넣는다. 안 받고 닫으면 다음에 켤 때 다시 뜬다.
/// 다른 팝업(업데이트·초대·크리스마스)이 떠 있거나 서버에서 받는 중이면 끝날 때까지 기다린다.
class RewardNoticePrompt extends StatefulWidget {
  const RewardNoticePrompt({super.key, required this.child});
  final Widget child;

  @override
  State<RewardNoticePrompt> createState() => _RewardNoticePromptState();
}

class _RewardNoticePromptState extends State<RewardNoticePrompt> {
  Timer? _timer;
  var _tries = 0;
  List<RewardNotice>? _notices;
  var _fetching = false;

  @override
  void initState() {
    super.initState();
    // 크리스마스 안내(1.2초 간격)와 박자를 달리해 같은 순간에 둘이 뜨지 않게 한다
    _timer = Timer.periodic(const Duration(milliseconds: 1500), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _tick() async {
    if (!mounted || ++_tries > 60) return _stop();
    final sync = AppScope.read(context).sync;
    if (sync == null) return _stop(); // 로그인 안 함 (테스트)
    if (sync.pulling.value) return;
    if (_notices == null) {
      if (_fetching) return;
      _fetching = true;
      try {
        _notices = await sync.remote.rewardNotices();
      } catch (e) {
        debugPrint('reward notices failed: ${e.runtimeType}');
        return _stop(); // 다음에 켤 때 다시
      } finally {
        _fetching = false;
      }
      if (_notices!.isEmpty) return _stop();
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return; // 다른 팝업이 닫히길 기다린다
    _stop();
    for (final n in _notices!) {
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      final got = await showRewardNotice(context, n, claim: () => sync.claimGift(n.id));
      if (got == false) return; // 받지 못했다 (오프라인 등). 나머지도 다음에 켤 때 다시
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 선물 팝업 하나. [받기]를 눌러 받았으면 true, 받기에 실패했으면 false, [나중에]로 닫았으면 null.
Future<bool?> showRewardNotice(BuildContext context, RewardNotice n, {required Future<void> Function() claim}) =>
    showAppDialog<bool>(context, dismissible: false, builder: (ctx) => _GiftDialog(notice: n, claim: claim));

class _GiftDialog extends StatefulWidget {
  const _GiftDialog({required this.notice, required this.claim});
  final RewardNotice notice;
  final Future<void> Function() claim;

  @override
  State<_GiftDialog> createState() => _GiftDialogState();
}

class _GiftDialogState extends State<_GiftDialog> {
  var _busy = false;

  Future<void> _take() async {
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await widget.claim();
      HapticFeedback.lightImpact();
      if (!mounted) return;
      showAppSnack(context, '${widget.notice.coins}코인을 받았어요');
      nav.pop(true);
    } catch (e) {
      debugPrint('gift claim failed: ${e.runtimeType}');
      if (!mounted) return;
      showAppSnack(context, '지금은 받을 수 없어요. 다음에 앱을 켜면 다시 받을 수 있어요');
      nav.pop(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final n = widget.notice;
    return AlertDialog(
      key: const Key('reward-notice'),
      backgroundColor: AppColors.surface,
      title: Text(n.title, style: t.titleLarge),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(n.body),
          if (n.coins > 0) ...[
            const SizedBox(height: Space.md),
            Center(
              child: StatChip(icon: Icons.circle, label: '${n.coins} 코인', color: AppColors.coin, bg: AppColors.coinSoft),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          key: const Key('reward-notice-later'),
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('나중에'),
        ),
        FilledButton(
          key: const Key('reward-notice-take'),
          onPressed: _busy ? null : _take,
          child: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('받기'),
        ),
      ],
    );
  }
}
