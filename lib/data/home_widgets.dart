import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../room/registry.dart';
import '../ui/room/minimi_sprite.dart';
import 'season.dart';
import 'store.dart';

/// 바탕화면 위젯에 오늘 달성률과 미니미 그림을 넘긴다.
/// 위젯은 iOS `HaruWidget`(ios/HaruWidget), Android `HaruWidgetProvider` 가 그린다.
class HomeWidgets {
  static const appGroup = 'group.com.harusari.app';
  static const iOSName = 'HaruWidget';
  static const androidName = 'HaruWidgetProvider';

  AppState? _s;
  AssetRegistry? _reg;
  String? _lastData, _lastLook;
  Future<void> _queue = Future.value();

  /// 로그인한 사람의 상태를 따라간다. 바뀔 때마다 위젯을 다시 그린다.
  void attach(AppState s, AssetRegistry? reg) {
    _s?.removeListener(push);
    _s = s;
    _reg = reg;
    s.addListener(push);
    push();
  }

  /// 로그아웃: 위젯은 "앱에서 시작해요"로 돌아간다.
  void detach() {
    _s?.removeListener(push);
    _s = null;
    _lastData = _lastLook = null;
    unawaited(_save({'signedIn': false}));
  }

  /// 지금 상태를 위젯에 넘긴다 (바뀐 게 없으면 넘기지 않는다).
  void push() {
    final s = _s;
    if (s == null || !s.onboarded) return;
    final data = snapshot(s);
    final look = _lookKey(s);
    final key = '$data|$look';
    if (key == _lastData && look == _lastLook) return;
    _lastData = key;
    // 한 줄로 세워 늦게 끝난 옛 그림이 새 그림을 덮지 않게 한다
    _queue = _queue.then((_) async {
      // 앱을 새로 켜도 같은 모습이면 다시 그리지 않는다: 위젯 그림이 바뀔 틈을 만들지 않는다
      _lastLook ??= await _read('minimiLook');
      if (look != _lastLook) {
        final png = await _minimiPng(s);
        if (png != null) {
          await _guard(() => HomeWidget.saveFile('minimi', png, extension: 'png', appGroupId: appGroup));
          await _guard(() => HomeWidget.saveWidgetData('minimiLook', look, appGroupId: appGroup));
          _lastLook = look;
        }
      }
      await _save(data);
    });
  }

  /// 위젯에 넘기는 값. 날짜가 지나면 위젯이 스스로 "새 하루"로 바꿔 그린다.
  @visibleForTesting
  static Map<String, Object> snapshot(AppState s) {
    final total = s.todayRoutines.length;
    final done = s.todayRoutines.where((r) => s.todayLog.completed.contains(r.id)).length;
    return {
      'signedIn': true,
      'date': DateFormat('yyyy-MM-dd').format(s.today),
      'done': done,
      'total': total,
      'name': s.profile.name.isEmpty ? '나' : s.profile.name,
      'line': total == 0
          ? '오늘은 쉬어가는 날이에요'
          : done == total
          ? '오늘 하루 다 살아냈어요!'
          : done == 0
          ? '오늘도 작은 것부터 시작해요'
          : '${total - done}개 남았어요',
      // 위젯이 이 사이에만 크리스마스 모습으로 그린다 (앱을 안 켜도 시각이 되면 스스로 바뀐다)
      'xmasStart': XmasSeason.start.millisecondsSinceEpoch,
      'xmasEnd': XmasSeason.end.millisecondsSinceEpoch,
    };
  }

  Future<void> _save(Map<String, Object> data) async {
    for (final e in data.entries) {
      await _guard(() => HomeWidget.saveWidgetData(e.key, e.value, appGroupId: appGroup));
    }
    await _guard(() => HomeWidget.updateWidget(iOSName: iOSName, androidName: androidName));
  }

  static Future<String?> _read(String key) async {
    try {
      return await HomeWidget.getWidgetData<String>(key, appGroupId: appGroup);
    } catch (_) {
      return null;
    }
  }

  static String _lookKey(AppState s) {
    final p = s.profile;
    return [p.outfitId, p.bottomId, p.accessoryId, p.earringId, p.minimi.toJson(), p.itemColors].join('/');
  }

  /// 정면 미니미 한 장 (64×96 프레임을 3배로, 픽셀 그대로).
  Future<Uint8List?> _minimiPng(AppState s) async {
    try {
      // 화면이 같은 시트를 읽는 중이면 preload 가 기다리지 않는다 → 다 읽힐 때까지 기다린다.
      // 끝내 없으면 예전(벡터) 그림을 넣지 않고 위젯의 지금 그림을 그대로 둔다 (다음 변화 때 다시 시도)
      for (var i = 0; i < 30 && !minimiSpriteReady(_reg, s.profile); i++) {
        await preloadMinimi(_reg, s.profile);
        if (minimiSpriteReady(_reg, s.profile)) break;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!minimiSpriteReady(_reg, s.profile)) return null;
      const scale = 3.0;
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec)..scale(scale);
      minimiDrawer(s.profile, frame: 0, registry: _reg)(canvas, const Rect.fromLTWH(0, 0, 64, 96));
      final img = await rec.endRecording().toImage((64 * scale).round(), (96 * scale).round());
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      return bytes?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  /// 위젯은 덤이다: 플러그인이 없거나(테스트·데스크톱) 저장에 실패해도 앱은 그대로 간다.
  static Future<void> _guard(Future<Object?> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('home widget: $e');
    }
  }
}
