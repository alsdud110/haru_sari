import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:haru_sari/app.dart';
import 'package:haru_sari/data/catalog.dart';
import 'package:haru_sari/data/store.dart';
import 'package:haru_sari/room/layout.dart';
import 'package:haru_sari/room/scene.dart';
import 'package:haru_sari/ui/room/room_editor_screen.dart';

import 'manifest_test.dart' show loadManifest;

/// 같은 가구를 사지 않고 여러 개 놓기 ('id@2' 배치 키)
void main() {
  final m = loadManifest();

  AppState makeState() {
    final s = AppState(MemoryKeyValue(), clock: () => DateTime(2026, 11, 11, 9), manifest: m);
    s.profile
      ..level = 10
      ..coins = 1000;
    s.buy(itemById('chair_wood')!);
    s.buy(itemById('frame_sun')!);
    s.buy(itemById('wall_sage')!);
    return s;
  }

  test('배치 키의 꼬리를 떼면 원래 가구다', () {
    expect(placedIdOf('chair_wood@2'), 'chair_wood');
    expect(baseIdOf('chair_wood@3'), 'chair_wood');
    expect(itemById('chair_wood@2')?.id, 'chair_wood');
    expect(m['chair_wood@2'], isNotNull);
  });

  test('하나 더 놓으면 사지 않고 놓인다. 개수 제한 없이 방에 자리가 있는 만큼', () {
    final s = makeState();
    final coins = s.profile.coins;
    final keys = <String>[];
    for (var i = 0; i < 5; i++) {
      final r = s.addCopy('chair_wood');
      expect(r.status, CopyStatus.ok);
      keys.add(r.key!);
    }
    expect(keys, ['chair_wood@2', 'chair_wood@3', 'chair_wood@4', 'chair_wood@5', 'chair_wood@6']);
    expect(s.placedCount('chair_wood'), 6, reason: '예전 상한(4개)을 넘어 놓인다');
    expect(s.profile.coins, coins, reason: '코인을 쓰지 않는다');
    expect(s.placedFurniture.where((i) => i.id == 'chair_wood').length, 1, reason: '목록에는 한 번만');
    // 서로 겹치지 않는다
    final rects = [for (final k in s.room.keysOf('chair_wood')) s.occupancy.rectOf(k, s.room.floor[k]!)];
    expect(rects.toSet().length, 6);
  });

  test('방이 꽉 찰 때까지 늘릴 수 있고, 자리가 없으면 멈춘다 (겹치지 않는다)', () {
    final s = makeState();
    var placed = 1;
    CopyStatus last = CopyStatus.ok;
    for (var i = 0; i < 300 && last == CopyStatus.ok; i++) {
      last = s.addCopy('chair_wood').status;
      if (last == CopyStatus.ok) placed++;
    }
    expect(last, CopyStatus.noRoom);
    expect(placed, greaterThan(4));
    expect(s.placedCount('chair_wood'), placed);
    final rects = [for (final k in s.room.keysOf('chair_wood')) s.occupancy.rectOf(k, s.room.floor[k]!)];
    expect(rects.toSet().length, placed);
  });

  test('벽 장식도 늘릴 수 있고, 벽지는 늘릴 수 없다', () {
    final s = makeState();
    expect(s.addCopy('frame_sun').status, CopyStatus.ok);
    expect(s.room.wall.containsKey('frame_sun@2'), isTrue);
    expect(s.addCopy('wall_sage').status, CopyStatus.notCopyable);
  });

  test('하나만 빼면 나머지는 남고, 원래 것을 빼면 다른 것이 이어받는다', () {
    final s = makeState();
    s.addCopy('chair_wood');
    final copyPos = s.room.floor['chair_wood@2'];
    expect(s.removeOne('chair_wood'), isTrue);
    expect(s.room.floor['chair_wood'], copyPos, reason: '남은 것이 원래 키로');
    expect(s.room.floor.containsKey('chair_wood@2'), isFalse);
    expect(s.storedItems.any((i) => i.id == 'chair_wood'), isFalse);
    // 마지막 하나를 빼면 보관함으로
    expect(s.removeOne('chair_wood'), isFalse);
    expect(s.storedItems.any((i) => i.id == 'chair_wood'), isTrue);
  });

  test('보관함으로 넣으면 하나 더 놓은 것까지 모두 빠진다', () {
    final s = makeState();
    s.addCopy('chair_wood');
    s.addCopy('chair_wood');
    s.putAway(itemById('chair_wood')!);
    expect(s.room.keysOf('chair_wood'), isEmpty);
  });

  test('배지 개수는 종류로 센다', () {
    final s = makeState();
    final before = s.room.kinds;
    s.addCopy('chair_wood');
    expect(s.room.kinds, before);
    expect(s.room.count, greaterThan(before));
  });

  test('저장했다 불러와도 남는다 (JSON)', () {
    final s = makeState();
    s.addCopy('chair_wood');
    final l = RoomLayout.fromJson(s.room.toJson());
    expect(l.keysOf('chair_wood'), ['chair_wood', 'chair_wood@2']);
    // 장면에 두 개 모두 그려진다
    final ids = RoomScene.build(l, m).entries.map((e) => e.id);
    expect(ids, containsAll(['chair_wood', 'chair_wood@2']));
  });

  testWidgets('방 꾸미기: 고른 가구를 하나 더 누르면 새 가구가 골라진다', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = makeState();
    await tester.pumpWidget(AppScope(state: s, child: const MaterialApp(home: RoomEditorScreen())));
    await tester.pump();
    // 의자 몸통을 탭해서 고른다
    final e = RoomScene.build(s.room, m).entries.firstWhere((e) => e.id == 'chair_wood');
    final f = find.byKey(const Key('room-editor-canvas'));
    final scale = tester.getSize(f).width / 512;
    await tester.tapAt(tester.getTopLeft(f) + Offset(e.box.rect.center.dx, e.box.top + e.box.height * 0.7) * scale);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.byKey(const Key('room-editor-add-copy')));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(s.placedCount('chair_wood'), 2);
    expect(find.text('원목 의자 · 2개'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('작은 화면(320)에서도 긴 가구 이름이 잘리지 않고 버튼이 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = makeState();
    s.buy(itemById('bed_navy')!); // '밤하늘 더블 침대'
    s.addCopy('bed_navy');
    await tester.pumpWidget(AppScope(state: s, child: const MaterialApp(home: RoomEditorScreen())));
    await tester.pump();
    final e = RoomScene.build(s.room, m).entries.firstWhere((e) => e.id == 'bed_navy');
    final f = find.byKey(const Key('room-editor-canvas'));
    final scale = tester.getSize(f).height / 432;
    await tester.tapAt(tester.getTopLeft(f) + Offset(e.box.rect.center.dx, e.box.top + e.box.height * 0.7) * scale);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final name = find.text('밤하늘 더블 침대 · 2개');
    expect(name, findsOneWidget);
    // 이름 줄이 패널 폭을 거의 다 쓴다 (예전엔 버튼에 밀려 몇 px만 남았다)
    expect(tester.getSize(name).width, greaterThan(200));
    expect(find.byKey(const Key('room-editor-add-copy')), findsOneWidget);
    expect(tester.takeException(), isNull, reason: '넘침(overflow) 없음');
    await tester.pump(const Duration(seconds: 3));
  });
}
