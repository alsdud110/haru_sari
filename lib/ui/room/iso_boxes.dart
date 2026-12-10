import 'package:flutter/material.dart';

import '../../data/catalog.dart';
import '../../room/iso.dart';
import '../../room/palette.dart';

/// PNG가 없는 방향 가구의 대체 그림: 상자를 쌓아 만든 입체.
/// 상자를 3D로 돌린 뒤 그리므로 네 방향이 모두 나오고, 명암도 광원(왼쪽 위)에 맞는다.
///
/// 좌표는 R0 기준 점유 칸 안의 위치 (x: 0~w, y: 0~d, 단위 타일)와 바닥에서의 높이 (z, px).
/// R0에서 앞면은 +y 쪽(왼쪽 아래)이다.
class IsoBox {
  const IsoBox(this.x0, this.y0, this.x1, this.y1, this.z0, this.z1, this.ramp, {this.pattern, this.ink = _cream})
      : shape = IsoShape.box;

  /// 둥근 덩어리 (눈사람 공 등). 상자 범위 안에 명암 있는 타원으로 그린다.
  /// 가로 반지름은 바닥 범위의 화면 폭, 세로 반지름은 높이의 절반이다. 깊이 순서는 상자처럼 정한다.
  const IsoBox.ball(this.x0, this.y0, this.x1, this.y1, this.z0, this.z1, this.ramp)
      : shape = IsoShape.ball,
        pattern = null,
        ink = _cream;

  /// 원기둥 (화분·기둥·갓·스툴 방석 등). 바닥 범위에 꼭 맞는 원을 z0에서 z1까지 세운다.
  const IsoBox.cyl(this.x0, this.y0, this.x1, this.y1, this.z0, this.z1, this.ramp)
      : shape = IsoShape.cyl,
        pattern = null,
        ink = _cream;

  final double x0, y0, x1, y1, z0, z1;

  final IsoShape shape;

  /// 같은 범위·높이·색으로 모양만 [shape]인 것 (회전할 때 쓴다)
  IsoBox _moved(double x0, double y0, double x1, double y1) => switch (shape) {
        IsoShape.box => IsoBox(x0, y0, x1, y1, z0, z1, ramp, pattern: pattern, ink: ink),
        IsoShape.ball => IsoBox.ball(x0, y0, x1, y1, z0, z1, ramp),
        IsoShape.cyl => IsoBox.cyl(x0, y0, x1, y1, z0, z1, ramp),
      };

  /// 윗면, 왼쪽 면, 오른쪽 면, 모서리선 색 (0xRRGGBB)
  final List<int> ramp;

  /// 천 무늬 (이불·방석·갓 등). 세 면에 모두 찍는다.
  final BoxPattern? pattern;

  /// 무늬 색 (윗면, 왼쪽 면, 오른쪽 면)
  final List<int> ink;
}

/// 상자를 무엇으로 그릴지: 각진 상자, 둥근 덩어리, 원기둥
enum IsoShape { box, ball, cyl }

/// 상자 면에 찍는 무늬.
enum BoxPattern { dots, check, stripe, heart, flower, hstripe, brick }

const _dots = BoxPattern.dots, _check = BoxPattern.check, _stripe = BoxPattern.stripe;
const _heart = BoxPattern.heart, _flower = BoxPattern.flower, _hstripe = BoxPattern.hstripe, _brick = BoxPattern.brick;

/// 가구 id 끝말로 정해지는 무늬 ('bed_heart' → 하트). 벽에 거는 가구가 쓴다.
BoxPattern patternOfId(String id) => switch (id.split('_').last) {
  'dot' => BoxPattern.dots,
  'check' => BoxPattern.check,
  'heart' => BoxPattern.heart,
  'floral' => BoxPattern.flower,
  'hstripe' => BoxPattern.hstripe,
  _ => BoxPattern.stripe,
};

const _wood = PixelPalette.wood;
const _cream = PixelPalette.cream;
final _paleFrame = [_cream[1], _cream[2], _cream[3], PixelPalette.floor[3]];
final _white = [_cream[0], _cream[1], _cream[2], PixelPalette.floor[3]];
const _sage = PixelPalette.sage, _sky = PixelPalette.sky, _terra = PixelPalette.terracotta;
const _butter = PixelPalette.butter, _tan = PixelPalette.floor;
final _lav = [...PixelPalette.lavender, PixelPalette.hair[7][2]];
final _pink = [...PixelPalette.hair[4], PixelPalette.ink[0]];
final _navy = [...PixelPalette.hair[5], PixelPalette.ink[1]];
final _grey = [...PixelPalette.hair[3], PixelPalette.ink[0]];
final _walnut = [...PixelPalette.hair[1], PixelPalette.ink[1]];
final _black = [...PixelPalette.hair[0], PixelPalette.ink[1]];
final _bear = [...PixelPalette.hair[2], PixelPalette.ink[0]];
final _green = [_sage[1], _sage[2], _sage[3], PixelPalette.ink[0]];
final _red = [...PixelPalette.hair[6], PixelPalette.ink[1]];

/// 벽돌 사이 줄눈 (윗면, 왼쪽 면, 오른쪽 면)
final _mortar = [_terra[1], _terra[0], _terra[1]];

/// 다리 넷: 모서리에서 [inset]만큼 들어온 자리에 굵기 [t], 높이 [h].
List<IsoBox> _legs(double w, double d, double inset, double t, double h, List<int> ramp) => [
  for (final x in [inset, w - inset - t])
    for (final y in [inset, d - inset - t]) IsoBox(x, y, x + t, y + t, 0, h, ramp),
];

List<IsoBox> _sofa(double w, List<int> c, [BoxPattern? p]) => [
  IsoBox(0.04, 0.1, w - 0.04, 0.94, 0, 14, c, pattern: p),
  IsoBox(0.04, 0.1, w - 0.04, 0.3, 14, 40, c, pattern: p), // 등받이
  IsoBox(0.04, 0.3, 0.2, 0.94, 14, 26, c, pattern: p), // 팔걸이
  IsoBox(w - 0.2, 0.3, w - 0.04, 0.94, 14, 26, c, pattern: p),
  IsoBox(0.2, 0.3, w - 0.2, 0.92, 14, 19, c, pattern: p), // 방석
  if (w > 1) IsoBox(0.26, 0.3, 0.5, 0.4, 19, 30, p == null ? _butter : _cream), // 쿠션
];

/// 무늬 이불 침대 (베개는 가로 칸 수만큼).
List<IsoBox> _bed(double w, double d, List<int> frame, List<int> blanket, BoxPattern p) {
  const m = 0.06;
  return [
    IsoBox(m, m, w - m, d - m, 0, 10, frame),
    IsoBox(m, m, w - m, m + 0.1, 10, 48, frame), // 헤드보드
    IsoBox(m, d - m - 0.08, w - m, d - m, 10, 16, frame), // 발판
    IsoBox(m + 0.04, m + 0.1, w - m - 0.04, 0.8, 10, 22, _cream), // 매트리스
    for (var i = 0; i < w; i++) IsoBox(i + 0.2, m + 0.16, i + 0.8, m + 0.5, 22, 27, _cream), // 베개
    IsoBox(m + 0.02, 0.8, w - m - 0.02, d - m - 0.08, 10, 24, blanket, pattern: p), // 이불
    IsoBox(m + 0.02, 0.8, w - m - 0.02, 0.96, 24, 26, _cream), // 이불 접힌 단
  ];
}

/// 색칠한 책상: 상판과 서랍에 무늬.
List<IsoBox> _desk(double w, List<int> c, BoxPattern p) => [
  for (final (x0, x1) in [(0.08, 0.18), (w - 0.18, w - 0.08)])
    for (final (y0, y1) in [(0.12, 0.22), (0.78, 0.88)]) IsoBox(x0, y0, x1, y1, 0, 36, _white), // 다리
  IsoBox(w - 0.75, 0.22, w - 0.18, 0.78, 16, 36, c, pattern: p), // 서랍
  IsoBox(w - 0.54, 0.78, w - 0.4, 0.8, 25, 28, _white), // 서랍 손잡이
  IsoBox(0.03, 0.07, w - 0.03, 0.93, 36, 41, c, pattern: p), // 상판
  IsoBox(0.03, 0.07, w - 0.03, 0.15, 41, 52, c), // 뒤쪽 가림판
  IsoBox(0.4, 0.5, 0.52, 0.62, 41, 48, _white), // 머그
];

/// 천을 씌운 의자: 방석과 등받이에 무늬.
List<IsoBox> _chair(List<int> c, BoxPattern p) => [
  ..._legs(1, 1, 0.22, 0.08, 14, _wood),
  IsoBox(0.18, 0.18, 0.82, 0.82, 14, 24, c, pattern: p), // 방석
  IsoBox(0.18, 0.18, 0.82, 0.3, 24, 46, c, pattern: p), // 등받이
];

/// 색을 바꿔 칠할 수 있는 라벤더 (모서리선도 같은 램프 색).
final _lilac = [...PixelPalette.lavender, PixelPalette.lavender[2]];

// 무늬 천을 쓴 가구 모양들. [c]가 천 색, [p]가 무늬.
List<IsoBox> _tableSide(List<int> c, BoxPattern p) => [
  IsoBox(0.44, 0.44, 0.56, 0.56, 0, 16, _wood),
  IsoBox(0.14, 0.14, 0.86, 0.86, 16, 30, c, pattern: p), // 식탁보
  IsoBox(0.4, 0.4, 0.54, 0.54, 30, 37, _white), // 머그
];

List<IsoBox> _tableCoffee(double w, List<int> c, BoxPattern p) => [
  ..._legs(w, 1, 0.16, 0.08, 8, _wood),
  IsoBox(0.08, 0.12, w - 0.08, 0.88, 8, 18, c, pattern: p), // 식탁보
  IsoBox(1.1, 0.35, 1.45, 0.6, 18, 21, _sage), // 책
];

List<IsoBox> _tableDining(double w, double d, List<int> c, BoxPattern p) => [
  ..._legs(w, d, 0.16, 0.1, 22, _wood),
  IsoBox(0.06, 0.06, w - 0.06, d - 0.06, 22, 36, c, pattern: p), // 식탁보
  IsoBox(0.9, 0.9, 1.1, 1.1, 36, 48, _white), // 꽃병
  IsoBox(0.86, 0.86, 1.14, 1.14, 48, 54, _green),
];

List<IsoBox> _fabricBoxes(List<int> c, BoxPattern p) => [
  IsoBox(0.14, 0.14, 0.86, 0.86, 0, 18, c, pattern: p),
  IsoBox(0.12, 0.12, 0.88, 0.88, 18, 20, _cream), // 뚜껑
  IsoBox(0.22, 0.22, 0.78, 0.78, 20, 34, c, pattern: p),
  IsoBox(0.2, 0.2, 0.8, 0.8, 34, 36, _cream),
];

List<IsoBox> _cabinet(List<int> c, BoxPattern p) => [
  IsoBox(0.12, 0.12, 0.88, 0.8, 0, 48, c, pattern: p),
  IsoBox(0.09, 0.09, 0.91, 0.86, 48, 51, _white), // 상판
  IsoBox(0.16, 0.8, 0.49, 0.83, 4, 44, c, pattern: p), // 문 둘
  IsoBox(0.51, 0.8, 0.84, 0.83, 4, 44, c, pattern: p),
  IsoBox(0.42, 0.83, 0.46, 0.85, 22, 28, _white), // 손잡이
  IsoBox(0.54, 0.83, 0.58, 0.85, 22, 28, _white),
];

List<IsoBox> _wardrobe(double w, List<int> c, BoxPattern p) => [
  IsoBox(0.08, 0.1, w - 0.08, 0.85, 0, 90, c, pattern: p),
  IsoBox(0.05, 0.07, w - 0.05, 0.9, 90, 94, _white),
  IsoBox(0.12, 0.85, w / 2 - 0.01, 0.88, 6, 86, c, pattern: p), // 문 둘
  IsoBox(w / 2 + 0.01, 0.85, w - 0.12, 0.88, 6, 86, c, pattern: p),
  IsoBox(w / 2 - 0.08, 0.88, w / 2 - 0.04, 0.9, 40, 52, _wood), // 손잡이
  IsoBox(w / 2 + 0.04, 0.88, w / 2 + 0.08, 0.9, 40, 52, _wood),
];

List<IsoBox> _lampMood(List<int> c, BoxPattern p) => [
  IsoBox(0.36, 0.36, 0.64, 0.64, 0, 6, _wood),
  IsoBox(0.26, 0.26, 0.74, 0.74, 6, 28, c, pattern: p),
];

List<IsoBox> _lampTable(List<int> c, BoxPattern p) => [
  IsoBox(0.34, 0.34, 0.66, 0.66, 0, 4, _wood),
  IsoBox(0.46, 0.46, 0.54, 0.54, 4, 30, _wood),
  IsoBox(0.24, 0.24, 0.76, 0.76, 30, 52, c, pattern: p),
];

List<IsoBox> _lampFloor(List<int> c, BoxPattern p) => [
  IsoBox(0.36, 0.36, 0.64, 0.64, 0, 4, _wood),
  IsoBox(0.47, 0.47, 0.53, 0.53, 4, 64, _wood),
  IsoBox(0.24, 0.24, 0.76, 0.76, 64, 90, c, pattern: p),
];

List<IsoBox> _plantBush(List<int> c, BoxPattern p) => [
  IsoBox(0.26, 0.26, 0.74, 0.74, 0, 16, c, pattern: p),
  IsoBox(0.22, 0.22, 0.78, 0.78, 16, 30, _green),
  IsoBox(0.32, 0.32, 0.68, 0.68, 30, 38, _green),
];

List<IsoBox> _plantFlowers(List<int> c, BoxPattern p) => [
  IsoBox(0.26, 0.26, 0.74, 0.74, 0, 14, c, pattern: p),
  IsoBox(0.28, 0.28, 0.72, 0.72, 14, 26, _green),
  IsoBox(0.32, 0.32, 0.46, 0.46, 26, 33, _pink),
  IsoBox(0.54, 0.36, 0.68, 0.5, 26, 35, _white),
  IsoBox(0.4, 0.54, 0.54, 0.68, 26, 32, _bear),
];

List<IsoBox> _plantTree(List<int> c, BoxPattern p) => [
  IsoBox(0.28, 0.28, 0.72, 0.72, 0, 18, c, pattern: p),
  IsoBox(0.46, 0.46, 0.54, 0.54, 18, 34, _wood),
  IsoBox(0.22, 0.22, 0.78, 0.78, 34, 50, _green),
  IsoBox(0.32, 0.32, 0.68, 0.68, 50, 60, _green),
];

/// 한 색으로 칠한 작은 상자 (전구·열매·단추). 모서리선도 같은 색이라 점처럼 보인다.
List<int> _solid(int c) => [c, c, c, c];

/// 전구 색: 빨강, 금빛, 하늘, 분홍, 하양
const _bulbs = [0xD9694F, 0xF2D27A, 0xBCD3E8, 0xF4B8C8, 0xFFF8EE];
const _coal = 0x3B2E28;

/// 상자 (x0,y0)-(x1,y1)의 네 옆면에 붙인 점들 (돌려도 어느 쪽에서든 보인다).
/// 면마다 [per]개, 높이 [z]에서 하나 걸러 [zig]px 올라간다. 색은 [colors]를 돌아가며 쓴다.
List<IsoBox> _studs(
  double x0,
  double y0,
  double x1,
  double y1,
  double z,
  List<int> colors, {
  int per = 3,
  double s = 0.05,
  double t = 2,
  double zig = 3,
  int shift = 0,
}) {
  const o = 0.03;
  // 점이 서로 겹칠 만큼 좁은 면에는 달지 않는다
  final wide = x1 - x0 >= per * s * 1.5, deep = y1 - y0 >= per * s * 1.5;
  final out = <IsoBox>[];
  var k = shift;
  for (var i = 0; i < per; i++) {
    final f = (i + 0.5) / per;
    final px = x0 + (x1 - x0) * f - s / 2, py = y0 + (y1 - y0) * f - s / 2;
    for (var face = 0; face < 4; face++) {
      if (face.isEven ? !wide : !deep) continue;
      final zz = z + (k.isOdd ? zig : 0), c = _solid(colors[k % colors.length]);
      k++;
      out.add(switch (face) {
        0 => IsoBox(px, y1, px + s, y1 + o, zz, zz + t, c), // 앞
        1 => IsoBox(x1, py, x1 + o, py + s, zz, zz + t, c), // 오른쪽
        2 => IsoBox(px, y0 - o, px + s, y0, zz, zz + t, c), // 뒤
        _ => IsoBox(x0 - o, py, x0, py + s, zz, zz + t, c), // 왼쪽
      });
    }
  }
  return out;
}

/// 리본을 십자로 두른 선물 상자: 가운데 줄·칸만 리본 색인 3×3 조각 (조각끼리 겹치지 않아야 순서가 맞는다).
/// 위에는 매듭과 양쪽 고리.
List<IsoBox> _gift(
  double x0,
  double y0,
  double x1,
  double y1,
  double z0,
  double z1,
  List<int> body,
  List<int> ribbon, {
  BoxPattern? pattern,
  List<int> ink = _cream,
}) {
  final xs = [x0, (x0 + x1) / 2 - 0.035, (x0 + x1) / 2 + 0.035, x1];
  final ys = [y0, (y0 + y1) / 2 - 0.035, (y0 + y1) / 2 + 0.035, y1];
  return [
    for (var i = 0; i < 3; i++)
      for (var j = 0; j < 3; j++)
        i == 1 || j == 1
            ? IsoBox(xs[i], ys[j], xs[i + 1], ys[j + 1], z0, z1, ribbon)
            : IsoBox(xs[i], ys[j], xs[i + 1], ys[j + 1], z0, z1, body, pattern: pattern, ink: ink),
    IsoBox(xs[1] - 0.01, ys[1] - 0.01, xs[2] + 0.01, ys[2] + 0.01, z1, z1 + 3, ribbon), // 매듭
    IsoBox(xs[1] - 0.09, ys[1], xs[1] - 0.01, ys[2], z1, z1 + 5, ribbon), // 고리 둘
    IsoBox(xs[2] + 0.01, ys[1], xs[2] + 0.09, ys[2], z1, z1 + 5, ribbon),
  ];
}

/// 트리 한 층: 잎 위에 눈이 얇게 쌓이고, 둘레에 전구와 방울을 단다.
List<IsoBox> _treeTier(int i, double m, double z0, double z1) {
  final big = z1 - z0 >= 12;
  return [
    IsoBox(m, m, 1 - m, 1 - m, z0, z1 - 2, _green),
    IsoBox(m, m, 1 - m, 1 - m, z1 - 2, z1, _white), // 눈
    ..._studs(m, m, 1 - m, 1 - m, z0 + 2, _bulbs, per: big ? 3 : 2, shift: i * 2),
    if (big) ..._studs(m, m, 1 - m, 1 - m, z0 + 7, const [0xB94A36, 0xE5B547, 0x9378BD], per: 2, s: 0.08, t: 4, zig: 0, shift: i),
  ];
}

/// id로 정해지는 가구 (R0 기준).
List<IsoBox>? _boxesById(String id, double w, double d) => switch (id) {
  'sofa_single' => _sofa(w, _terra),
  'sofa_cream' => _sofa(w, _paleFrame),
  'sofa_sage' => _sofa(w, _sage),
  'sofa_pink' => _sofa(w, _pink),
  // 납작한 덩어리 위에 뒤쪽 등받이 덩어리
  'chair_bean' => [
    IsoBox.ball(0.12, 0.12, 0.88, 0.88, 0, 12, _lav),
    IsoBox.ball(0.16, 0.12, 0.84, 0.6, 12, 29, _lav), // 등받이: 앉는 자리 위로 넉넉히 덮어 떠 보이지 않게
  ],
  'chair_stool' => [..._legs(w, d, 0.27, 0.08, 18, _wood), IsoBox.cyl(0.2, 0.2, 0.8, 0.8, 18, 23, _terra)],
  'table_side' => [
    IsoBox(0.44, 0.44, 0.56, 0.56, 0, 26, _wood),
    IsoBox(0.2, 0.2, 0.8, 0.8, 26, 30, _wood),
    IsoBox(0.35, 0.35, 0.6, 0.55, 30, 33, _sky), // 책
  ],
  'table_coffee' => [
    ..._legs(w, d, 0.16, 0.08, 14, _wood),
    IsoBox(0.1, 0.15, w - 0.1, 0.85, 14, 18, _wood),
    IsoBox(0.5, 0.4, 0.62, 0.52, 18, 24, _terra), // 머그
    IsoBox(1.1, 0.35, 1.45, 0.6, 18, 21, _sage), // 책
  ],
  'table_dining' => [
    ..._legs(w, d, 0.16, 0.1, 30, _wood),
    IsoBox(0.1, 0.1, w - 0.1, d - 0.1, 30, 35, _wood),
    IsoBox(0.7, 0.1, 1.3, d - 0.1, 35, 36, _cream), // 러너
    IsoBox(0.9, 0.9, 1.1, 1.1, 36, 48, _sage), // 꽃병
  ],
  'nightstand' => [
    IsoBox(0.15, 0.1, 0.85, 0.8, 0, 30, _wood),
    IsoBox(0.12, 0.07, 0.88, 0.86, 30, 33, _wood),
    IsoBox(0.2, 0.8, 0.8, 0.83, 6, 26, _wood), // 서랍
    IsoBox(0.44, 0.83, 0.56, 0.85, 15, 18, _butter), // 손잡이
    IsoBox(0.42, 0.36, 0.58, 0.52, 33, 38, _wood),
    IsoBox(0.34, 0.28, 0.66, 0.6, 38, 48, _butter), // 갓
  ],
  'shelf_cube' => [
    IsoBox(0.1, 0.15, 0.9, 0.75, 0, 50, _paleFrame),
    IsoBox(0.12, 0.75, 0.5, 0.85, 2, 24, _sage), // 수납함 넷
    IsoBox(0.5, 0.75, 0.88, 0.85, 2, 24, _terra),
    IsoBox(0.12, 0.75, 0.5, 0.85, 26, 48, _butter),
    IsoBox(0.5, 0.75, 0.88, 0.85, 26, 48, _sky),
  ],
  'drawer_wood' => [
    IsoBox(0.08, 0.1, w - 0.08, 0.8, 0, 44, _wood),
    IsoBox(0.05, 0.07, w - 0.05, 0.86, 44, 48, _wood),
    for (final z in [4.0, 17.0, 30.0]) IsoBox(0.14, 0.8, w - 0.14, 0.84, z, z + 11, _wood), // 서랍 셋
    for (final z in [8.0, 21.0, 34.0]) IsoBox(w / 2 - 0.1, 0.84, w / 2 + 0.1, 0.86, z, z + 3, _butter), // 손잡이
    IsoBox(0.3, 0.3, 0.45, 0.45, 48, 54, _terra), // 화분
    IsoBox(0.26, 0.26, 0.49, 0.49, 54, 62, _green),
  ],
  'bookcase_tall' => [
    IsoBox(0.08, 0.1, w - 0.08, 0.5, 0, 84, _wood),
    for (final z in [0.0, 26.0, 52.0, 78.0]) IsoBox(0.08, 0.5, w - 0.08, 0.66, z, z + 4, _wood), // 선반
    for (final (row, z) in [4.0, 30.0, 56.0].indexed)
      for (var i = 0; i < 6; i++)
        if ((i + row) % 4 != 3) // 군데군데 빈 칸
          IsoBox(0.14 + i * 0.28, 0.5, 0.4 + i * 0.28, 0.62, z, z + 16 + (i + row) % 3 * 3, [
            _sage,
            _terra,
            _sky,
            _butter,
            _lav,
          ][(i + row * 2) % 5]),
  ],
  'wardrobe_white' => [
    IsoBox(0.08, 0.1, w - 0.08, 0.85, 0, 90, _white),
    IsoBox(0.05, 0.07, w - 0.05, 0.9, 90, 94, _white),
    IsoBox(0.12, 0.85, w / 2 - 0.01, 0.88, 6, 86, _white), // 문 둘
    IsoBox(w / 2 + 0.01, 0.85, w - 0.12, 0.88, 6, 86, _white),
    IsoBox(w / 2 - 0.08, 0.88, w / 2 - 0.04, 0.9, 40, 52, _wood), // 손잡이
    IsoBox(w / 2 + 0.04, 0.88, w / 2 + 0.08, 0.9, 40, 52, _wood),
  ],
  'tv_stand' => [
    IsoBox(0.06, 0.2, w - 0.06, 0.85, 0, 20, _wood),
    IsoBox(0.12, 0.85, w / 2 - 0.02, 0.88, 4, 16, _wood), // 문 둘
    IsoBox(w / 2 + 0.02, 0.85, w - 0.12, 0.88, 4, 16, _wood),
    IsoBox(w / 2 - 0.1, 0.4, w / 2 + 0.1, 0.55, 20, 24, _black),
    IsoBox(0.35, 0.42, w - 0.35, 0.5, 24, 54, _black), // 화면
  ],
  'fridge_mint' => [
    IsoBox(0.15, 0.12, 0.85, 0.8, 0, 52, _sage),
    IsoBox(0.17, 0.8, 0.83, 0.83, 2, 30, _sage), // 문 둘
    IsoBox(0.17, 0.8, 0.83, 0.83, 32, 50, _sage),
    IsoBox(0.7, 0.83, 0.74, 0.85, 20, 28, _white), // 손잡이
    IsoBox(0.7, 0.83, 0.74, 0.85, 34, 42, _white),
  ],
  // 둥근 토분에 둥근 기둥 선인장 (꼭대기는 둥글게)
  'plant_cactus' => [
    IsoBox.cyl(0.26, 0.26, 0.74, 0.74, 0, 12, _terra),
    IsoBox.cyl(0.38, 0.38, 0.62, 0.62, 12, 31, _green),
    IsoBox.ball(0.38, 0.38, 0.62, 0.62, 31, 37, _green),
    IsoBox.cyl(0.62, 0.44, 0.74, 0.56, 20, 29, _green),
    IsoBox.cyl(0.26, 0.44, 0.38, 0.56, 16, 23, _green),
  ],
  // 둥근 화분에 둥근 잎 덩어리, 그 위에 동그란 꽃 셋
  'plant_flower' => [
    IsoBox.cyl(0.26, 0.26, 0.74, 0.74, 0, 12, _white),
    IsoBox.ball(0.24, 0.24, 0.76, 0.76, 12, 24, _green),
    IsoBox.ball(0.3, 0.3, 0.46, 0.46, 24, 31, _pink),
    IsoBox.ball(0.54, 0.36, 0.7, 0.52, 25, 32, _butter),
    IsoBox.ball(0.4, 0.54, 0.56, 0.7, 24, 30, _terra),
  ],
  // 둥근 화분, 둥근 줄기, 잎은 큰 덩어리 위에 작은 덩어리, 옆으로 삐져나온 작은 덩어리 둘
  // (조각끼리 부피가 겹치지 않게 놓아야 그리는 순서가 맞는다)
  'plant_tree' => [
    IsoBox.cyl(0.24, 0.24, 0.76, 0.76, 0, 16, _white),
    IsoBox.cyl(0.46, 0.46, 0.54, 0.54, 16, 42, _wood),
    IsoBox.ball(0.2, 0.2, 0.8, 0.8, 42, 66, _green),
    IsoBox.ball(0.8, 0.4, 0.98, 0.6, 48, 60, _green),
    IsoBox.ball(0.4, 0.8, 0.6, 0.98, 45, 57, _green),
    IsoBox.ball(0.3, 0.3, 0.7, 0.7, 66, 84, _green),
  ],
  // 둥근 받침 위에 동그랗게 빛나는 등
  'lamp_mood' => [IsoBox.cyl(0.3, 0.3, 0.7, 0.7, 0, 6, _wood), IsoBox.ball(0.26, 0.26, 0.74, 0.74, 6, 29, _butter)],
  // 둥근 받침·기둥·갓
  'lamp_floor' => [
    IsoBox.cyl(0.3, 0.3, 0.7, 0.7, 0, 4, _wood),
    IsoBox.cyl(0.46, 0.46, 0.54, 0.54, 4, 66, _wood),
    IsoBox.cyl(0.22, 0.22, 0.78, 0.78, 66, 90, _butter),
  ],
  'decor_books' => [
    IsoBox(0.25, 0.3, 0.7, 0.65, 0, 5, _sky),
    IsoBox(0.28, 0.32, 0.72, 0.68, 5, 10, _terra),
    IsoBox(0.3, 0.3, 0.66, 0.62, 10, 14, _sage),
  ],
  // 둥근 몸통·머리에 동그란 귀·팔·발. 얼굴은 머리 앞쪽(+y) 표면에 붙인다.
  'decor_bear' => [
    IsoBox.ball(0.3, 0.3, 0.7, 0.7, 0, 19, _bear), // 몸통
    IsoBox.ball(0.17, 0.43, 0.3, 0.57, 7, 15, _bear), // 팔
    IsoBox.ball(0.7, 0.43, 0.83, 0.57, 7, 15, _bear),
    IsoBox.ball(0.28, 0.7, 0.44, 0.84, 0, 7, _bear), // 발
    IsoBox.ball(0.56, 0.7, 0.72, 0.84, 0, 7, _bear),
    IsoBox.ball(0.28, 0.28, 0.72, 0.72, 19, 32, _bear), // 머리
    // 귀는 머리 위에 따로 얹는다 (머리와 부피가 겹치면 방향에 따라 한쪽이 머리에 가려진다)
    IsoBox.ball(0.24, 0.42, 0.38, 0.56, 32, 38, _bear),
    IsoBox.ball(0.62, 0.42, 0.76, 0.56, 32, 38, _bear),
    IsoBox.ball(0.43, 0.72, 0.57, 0.8, 22, 28, _white), // 주둥이
    IsoBox(0.48, 0.8, 0.52, 0.82, 25, 27, _solid(_coal)), // 코
    IsoBox(0.41, 0.72, 0.45, 0.74, 28, 30, _solid(_coal)), // 눈
    IsoBox(0.57, 0.72, 0.61, 0.74, 28, 30, _solid(_coal)),
  ],
  // 둥근 나무 받침 위의 동그란 유리 어항, 앞에 비치는 물고기 한 마리
  'decor_fishbowl' => [
    IsoBox.cyl(0.2, 0.2, 0.8, 0.8, 0, 10, _wood), // 받침
    IsoBox.ball(0.22, 0.22, 0.78, 0.78, 10, 43, _sky), // 유리 어항
    IsoBox.cyl(0.38, 0.38, 0.62, 0.62, 43, 45, _sky), // 위 입구
    IsoBox(0.5, 0.78, 0.6, 0.8, 24, 28, _solid(_terra[1])), // 물고기
    IsoBox(0.6, 0.78, 0.63, 0.8, 23, 29, _solid(_terra[1])), // 꼬리
  ],
  'decor_mirror' => [
    IsoBox(0.25, 0.4, 0.75, 0.6, 0, 4, _wood),
    IsoBox(0.25, 0.44, 0.75, 0.5, 4, 76, _wood),
    IsoBox(0.3, 0.5, 0.7, 0.52, 8, 72, _sky), // 거울 면
  ],
  'decor_cattower' => [
    // 기둥과 발판은 둥글게, 집은 네모 그대로, 꼭대기 고양이는 동그랗게 웅크린다
    IsoBox.cyl(0.12, 0.12, 0.88, 0.88, 0, 6, _paleFrame),
    IsoBox.cyl(0.24, 0.24, 0.41, 0.41, 6, 50, _tan), // 기둥
    IsoBox(0.45, 0.2, 0.85, 0.6, 6, 30, _sage), // 집
    IsoBox.cyl(0.1, 0.1, 0.62, 0.62, 50, 54, _paleFrame),
    IsoBox.cyl(0.24, 0.24, 0.41, 0.41, 54, 84, _tan),
    IsoBox.cyl(0.08, 0.08, 0.58, 0.58, 84, 88, _paleFrame),
    IsoBox.ball(0.18, 0.18, 0.48, 0.48, 88, 94, _grey), // 고양이
  ],
  'decor_xmas' => [
    IsoBox(0.38, 0.38, 0.62, 0.62, 0, 10, _wood),
    IsoBox(0.15, 0.15, 0.85, 0.85, 10, 30, _green),
    IsoBox(0.24, 0.24, 0.76, 0.76, 30, 48, _green),
    IsoBox(0.33, 0.33, 0.67, 0.67, 48, 64, _green),
    IsoBox(0.45, 0.45, 0.55, 0.55, 64, 72, _butter), // 별
  ],
  // 크리스마스
  'decor_xmas_tree' => [
    ..._gift(0.03, 0.64, 0.3, 0.93, 0, 9, _red, _butter), // 트리 밑 선물 셋
    ..._gift(0.68, 0.05, 0.95, 0.3, 0, 7, _sky, _red, pattern: _dots),
    ..._gift(0.7, 0.66, 0.93, 0.9, 0, 6, _green, _white),
    IsoBox(0.36, 0.36, 0.64, 0.64, 0, 5, _butter), // 금빛 화분과 빨간 띠
    IsoBox(0.36, 0.36, 0.64, 0.64, 5, 7, _red),
    IsoBox(0.36, 0.36, 0.64, 0.64, 7, 12, _butter),
    IsoBox(0.45, 0.45, 0.55, 0.55, 12, 16, _wood),
    for (final (i, (m, z0, z1)) in const [
      (0.05, 16.0, 30.0),
      (0.12, 30.0, 43.0),
      (0.19, 43.0, 55.0),
      (0.26, 55.0, 66.0),
      (0.32, 66.0, 76.0),
      (0.38, 76.0, 85.0),
    ].indexed)
      ..._treeTier(i, m, z0, z1),
    IsoBox(0.44, 0.44, 0.56, 0.56, 85, 97, _butter), // 별: 가운데와 네 갈래
    IsoBox(0.34, 0.47, 0.44, 0.53, 89, 93, _butter),
    IsoBox(0.56, 0.47, 0.66, 0.53, 89, 93, _butter),
    IsoBox(0.47, 0.34, 0.53, 0.44, 89, 93, _butter),
    IsoBox(0.47, 0.56, 0.53, 0.66, 89, 93, _butter),
    IsoBox(0.47, 0.47, 0.53, 0.53, 97, 101, _butter),
  ],
  'decor_gifts' => [
    ..._gift(0.06, 0.08, 0.52, 0.54, 0, 18, _red, _butter),
    ..._gift(0.08, 0.1, 0.24, 0.26, 18, 26, _sky, _white), // 큰 상자 위 작은 상자
    IsoBox(0.38, 0.54, 0.44, 0.56, 7, 12, _white), // 이름표
    ..._gift(0.58, 0.44, 0.92, 0.84, 0, 12, _green, _red, pattern: _dots),
    ..._gift(0.1, 0.62, 0.44, 0.92, 0, 9, _white, _green, pattern: _stripe, ink: [_red[1], _red[1], _red[2]]),
    // 바닥에 놓인 지팡이 사탕
    for (var i = 0; i < 6; i++) IsoBox(0.56 + i * 0.05, 0.88, 0.61 + i * 0.05, 0.94, 0, 3, _solid(i.isEven ? _red[1] : _cream[0])),
    IsoBox(0.86, 0.88, 0.91, 0.94, 3, 7, _solid(_red[1])),
    IsoBox(0.81, 0.88, 0.86, 0.94, 7, 10, _solid(_cream[0])),
  ],
  'decor_snowman' => [
    // 몸통·머리·목도리·모자 챙은 둥근 덩어리. 얼굴·단추는 공 앞쪽(+y) 표면에 붙인다.
    IsoBox.ball(0.2, 0.2, 0.8, 0.8, 0, 2, _white), // 눈 더미
    IsoBox.ball(0.26, 0.26, 0.74, 0.74, 2, 27, _white), // 아래 공
    IsoBox.ball(0.335, 0.335, 0.665, 0.665, 27, 42, _white), // 가운데 공
    IsoBox.ball(0.32, 0.32, 0.68, 0.68, 42, 45, _red), // 목도리
    IsoBox.ball(0.36, 0.36, 0.64, 0.64, 45, 58, _white), // 머리
    IsoBox(0.56, 0.68, 0.62, 0.7, 34, 43, _solid(_red[1])), // 늘어진 목도리 끝 (가늘어서 테두리 없이 한 색)
    IsoBox(0.47, 0.665, 0.53, 0.695, 31, 33, _solid(_coal)), // 단추
    IsoBox(0.47, 0.665, 0.53, 0.695, 35, 37, _solid(_coal)),
    IsoBox(0.47, 0.74, 0.53, 0.77, 14, 16, _solid(_coal)),
    IsoBox(0.06, 0.48, 0.33, 0.52, 34, 36, _wood), // 나뭇가지 팔과 손가락
    IsoBox(0.06, 0.48, 0.1, 0.52, 36, 40, _wood),
    IsoBox(0.67, 0.48, 0.94, 0.52, 35, 37, _wood),
    IsoBox(0.9, 0.48, 0.94, 0.52, 37, 41, _wood),
    IsoBox(0.41, 0.64, 0.46, 0.66, 52, 54, _solid(_coal)), // 눈
    IsoBox(0.54, 0.64, 0.59, 0.66, 52, 54, _solid(_coal)),
    IsoBox(0.48, 0.64, 0.53, 0.76, 49, 51, _terra), // 당근 코
    IsoBox(0.37, 0.64, 0.41, 0.65, 49, 51, _solid(_terra[1])), // 볼
    IsoBox(0.6, 0.64, 0.64, 0.65, 49, 51, _solid(_terra[1])),
    IsoBox.ball(0.33, 0.33, 0.67, 0.67, 58, 60, _black), // 모자 챙, 빨간 띠, 몸통
    IsoBox(0.42, 0.42, 0.58, 0.58, 60, 63, _red),
    IsoBox(0.44, 0.58, 0.5, 0.6, 60, 63, _solid(_sage[2])), // 띠에 꽂은 호랑가시
    IsoBox(0.5, 0.58, 0.53, 0.6, 60, 63, _solid(_red[0])),
    IsoBox(0.42, 0.42, 0.58, 0.58, 63, 71, _black),
  ],
  'fireplace' => [
    IsoBox(0.06, 0.1, w - 0.06, 0.5, 0, 56, _terra, pattern: _brick, ink: _mortar),
    IsoBox(0.06, 0.5, 0.5, 0.78, 0, 56, _terra, pattern: _brick, ink: _mortar), // 기둥 둘
    IsoBox(w - 0.5, 0.5, w - 0.06, 0.78, 0, 56, _terra, pattern: _brick, ink: _mortar),
    IsoBox(0.5, 0.5, w - 0.5, 0.56, 0, 42, _black), // 불 때는 곳 안쪽
    IsoBox(0.5, 0.5, w - 0.5, 0.78, 42, 56, _terra, pattern: _brick, ink: _mortar), // 위 가로대
    IsoBox(0.02, 0.78, w - 0.02, 0.98, 0, 3, _white, pattern: _check, ink: [_cream[2], _cream[2], _cream[3]]), // 바닥 돌
    for (final x in [0.66, 1.18, 1.26]) IsoBox(x, 0.8, x + 0.04, 0.84, 3, 4, _solid(_butter[2])), // 불씨
    IsoBox(0.62, 0.6, w - 0.62, 0.68, 0, 4, _wood), // 엇갈린 장작
    IsoBox(0.94, 0.57, 1.06, 0.76, 4, 8, _wood),
    IsoBox(0.7, 0.6, 0.92, 0.72, 4, 14, _terra), // 불꽃
    IsoBox(0.92, 0.6, 1.08, 0.72, 8, 22, _butter),
    IsoBox(1.08, 0.6, 1.3, 0.72, 4, 13, _terra),
    IsoBox(0.76, 0.62, 0.84, 0.68, 14, 19, _red),
    IsoBox(1.16, 0.62, 1.24, 0.68, 13, 17, _red),
    IsoBox(0.96, 0.62, 1.04, 0.7, 22, 28, _solid(_butter[0])),
    IsoBox(0.02, 0.06, w - 0.02, 0.86, 56, 60, _wood), // 선반
    // 양말 셋: 털 단, 몸통, 발끝
    for (final (x, body) in [(0.18, _red), (0.86, _green), (1.54, _red)]) ...[
      IsoBox(x, 0.8, x + 0.2, 0.84, 50, 55, _white),
      IsoBox(x, 0.8, x + 0.2, 0.84, 41, 50, body, pattern: body == _green ? null : _hstripe),
      IsoBox(x + 0.2, 0.8, x + 0.3, 0.84, 41, 45, body),
    ],
    IsoBox(0.08, 0.3, w - 0.08, 0.5, 60, 64, _green), // 솔잎 장식과 전구
    ..._studs(0.08, 0.3, w - 0.08, 0.5, 61, _bulbs, per: 7, zig: 1),
    IsoBox(0.1, 0.36, 0.2, 0.44, 64, 67, _red), // 솔잎 양 끝 리본
    IsoBox(w - 0.2, 0.36, w - 0.1, 0.44, 64, 67, _red),
    IsoBox(0.3, 0.12, 0.4, 0.22, 60, 74, _white), // 초 둘
    IsoBox(0.33, 0.15, 0.37, 0.19, 74, 78, _solid(_butter[1])),
    IsoBox(0.44, 0.14, 0.52, 0.22, 60, 70, _red),
    IsoBox(0.46, 0.16, 0.5, 0.2, 70, 74, _solid(_butter[1])),
    ..._gift(w - 0.44, 0.1, w - 0.2, 0.26, 60, 66, _sky, _red), // 작은 선물
  ],
  'bed_xmas' => [
    ..._bed(w, d, _wood, _red, _check),
    for (final x in [0.06, w - 0.16]) IsoBox(x, 0.06, x + 0.1, 0.16, 48, 52, _wood), // 기둥 장식
    ..._studs(0.06, 0.06, w - 0.06, 0.16, 43, _bulbs, per: 4, s: 0.04, zig: 2), // 머리판 전구
    IsoBox(0.36, 0.24, 0.6, 0.44, 27, 35, _bear), // 산타 모자 쓴 곰 인형
    IsoBox(0.38, 0.26, 0.58, 0.42, 35, 42, _bear),
    IsoBox(0.42, 0.42, 0.52, 0.46, 37, 40, _white), // 주둥이
    IsoBox(0.42, 0.42, 0.45, 0.43, 40, 42, _solid(_coal)), // 눈
    IsoBox(0.5, 0.42, 0.53, 0.43, 40, 42, _solid(_coal)),
    IsoBox(0.36, 0.26, 0.4, 0.3, 42, 46, _bear), // 귀
    IsoBox(0.56, 0.26, 0.6, 0.3, 42, 46, _bear),
    IsoBox(0.4, 0.28, 0.56, 0.4, 42, 44, _white),
    IsoBox(0.43, 0.31, 0.53, 0.37, 44, 48, _red),
    IsoBox(0.46, 0.33, 0.5, 0.36, 48, 50, _solid(_cream[0])),
    IsoBox(0.08, 1.4, w - 0.08, 1.7, 24, 27, _green, pattern: _hstripe), // 발치에 접어 둔 니트 담요
  ],
  'sofa_xmas' => [
    ..._legs(w, 1, 0.1, 0.06, 3, _wood),
    for (final b in _sofa(w, _red, _dots)) IsoBox(b.x0, b.y0, b.x1, b.y1, b.z0 + 3, b.z1 + 3, b.ramp, pattern: b.pattern, ink: b.ink),
    IsoBox(w - 0.5, 0.3, w - 0.26, 0.4, 22, 33, _green, pattern: _check), // 쿠션
    IsoBox(0.0, 0.4, 0.04, 0.72, 14, 29, _white, pattern: _hstripe, ink: [_red[1], _red[1], _red[2]]), // 팔걸이에 걸친 담요
    IsoBox(0.0, 0.4, 0.22, 0.72, 29, 31, _white, pattern: _hstripe, ink: [_red[1], _red[1], _red[2]]),
    ..._studs(0.04, 0.1, w - 0.04, 0.3, 38, _bulbs, per: 5, s: 0.04, zig: 2), // 등받이 전구
  ],
  'table_xmas' => [
    IsoBox(0.32, 0.32, 0.68, 0.68, 0, 2, _wood),
    IsoBox(0.44, 0.44, 0.56, 0.56, 2, 18, _wood),
    IsoBox(0.12, 0.12, 0.88, 0.88, 18, 26, _green, pattern: _check), // 식탁보
    IsoBox(0.2, 0.22, 0.58, 0.6, 26, 33, _white), // 2단 케이크
    IsoBox(0.2, 0.22, 0.58, 0.6, 33, 34, _red),
    IsoBox(0.27, 0.29, 0.51, 0.53, 34, 39, _white),
    IsoBox(0.22, 0.54, 0.26, 0.58, 34, 37, _solid(_red[1])), // 딸기
    IsoBox(0.52, 0.54, 0.56, 0.58, 34, 37, _solid(_red[1])),
    IsoBox(0.31, 0.44, 0.35, 0.48, 39, 42, _solid(_red[1])),
    IsoBox(0.41, 0.33, 0.44, 0.36, 39, 45, _solid(_terra[0])), // 초
    IsoBox(0.41, 0.33, 0.44, 0.36, 45, 48, _solid(_butter[1])),
    IsoBox(0.64, 0.62, 0.78, 0.76, 26, 33, _red), // 코코아 잔과 마시멜로
    IsoBox(0.78, 0.67, 0.81, 0.71, 28, 31, _red),
    IsoBox(0.65, 0.63, 0.77, 0.75, 33, 34, _bear),
    IsoBox(0.68, 0.66, 0.72, 0.7, 34, 36, _solid(_cream[0])),
    IsoBox(0.62, 0.18, 0.84, 0.4, 26, 27, _white), // 쿠키 접시
    IsoBox(0.65, 0.21, 0.72, 0.28, 27, 28, _wood),
    IsoBox(0.74, 0.3, 0.81, 0.37, 27, 28, _butter),
  ],
  'lamp_candle' => [
    IsoBox(0.14, 0.14, 0.86, 0.86, 0, 3, _butter), // 금빛 받침
    IsoBox(0.14, 0.7, 0.86, 0.86, 3, 7, _green), // 둘레 솔잎
    IsoBox(0.14, 0.14, 0.86, 0.3, 3, 7, _green),
    IsoBox(0.14, 0.3, 0.3, 0.7, 3, 7, _green),
    IsoBox(0.7, 0.3, 0.86, 0.7, 3, 7, _green),
    for (final (x, y) in [(0.22, 0.74), (0.5, 0.78), (0.76, 0.2), (0.18, 0.4), (0.74, 0.5)])
      IsoBox(x, y, x + 0.05, y + 0.05, 7, 9, _solid(_red[1])), // 열매
    IsoBox(0.7, 0.72, 0.8, 0.82, 7, 11, _wood), // 솔방울
    IsoBox(0.42, 0.34, 0.56, 0.48, 3, 32, _white), // 초 셋과 촛농
    IsoBox(0.47, 0.39, 0.51, 0.43, 32, 37, _solid(_butter[1])),
    IsoBox(0.32, 0.52, 0.44, 0.64, 3, 22, _red),
    IsoBox(0.34, 0.64, 0.37, 0.65, 17, 22, _solid(_cream[0])),
    IsoBox(0.36, 0.56, 0.4, 0.6, 22, 27, _solid(_butter[1])),
    IsoBox(0.54, 0.52, 0.66, 0.64, 3, 17, _red),
    IsoBox(0.6, 0.64, 0.63, 0.65, 13, 17, _solid(_cream[0])),
    IsoBox(0.58, 0.56, 0.62, 0.6, 17, 22, _solid(_butter[1])),
  ],
  // 루돌프
  'decor_reindeer' => [
    for (final x in [0.32, 0.58])
      for (final y in [0.22, 0.62]) ...[
        IsoBox(x, y, x + 0.1, y + 0.1, 0, 3, _black), // 발굽
        IsoBox(x, y, x + 0.1, y + 0.1, 3, 14, _walnut),
      ],
    IsoBox(0.28, 0.18, 0.72, 0.76, 14, 30, _wood), // 몸통
    IsoBox(0.38, 0.76, 0.62, 0.78, 17, 29, _white), // 가슴 털
    IsoBox(0.44, 0.14, 0.56, 0.18, 23, 30, _white), // 꼬리
    IsoBox(0.36, 0.56, 0.64, 0.76, 30, 36, _wood), // 목
    IsoBox(0.34, 0.54, 0.66, 0.78, 36, 40, _red), // 빨간 목걸이와 금방울
    IsoBox(0.46, 0.78, 0.54, 0.82, 34, 38, _solid(_butter[1])),
    IsoBox(0.32, 0.54, 0.68, 0.84, 40, 54, _wood), // 머리
    IsoBox(0.38, 0.84, 0.62, 0.93, 40, 47, _bear), // 주둥이
    IsoBox(0.45, 0.93, 0.55, 0.97, 42, 46, _solid(_red[0])), // 빛나는 코
    IsoBox(0.38, 0.84, 0.44, 0.86, 48, 51, _solid(_coal)), // 눈
    IsoBox(0.56, 0.84, 0.62, 0.86, 48, 51, _solid(_coal)),
    IsoBox(0.2, 0.62, 0.32, 0.7, 47, 51, _walnut), // 처진 귀
    IsoBox(0.68, 0.62, 0.8, 0.7, 47, 51, _walnut),
    // 가지 뿔: 줄기 → 바깥으로 벌어진 가지 → 끝에서 위로 솟은 가지 둘
    for (final (x0, x1, out0, out1) in [(0.38, 0.42, 0.18, 0.38), (0.58, 0.62, 0.62, 0.82)]) ...[
      IsoBox(x0, 0.64, x1, 0.68, 54, 64, _bear),
      IsoBox(out0, 0.64, out1, 0.68, 64, 66, _bear),
      IsoBox(out0, 0.64, out0 + 0.04, 0.68, 66, 72, _bear),
      IsoBox(out1 - 0.04, 0.64, out1, 0.68, 66, 70, _bear),
      IsoBox((out0 + out1) / 2 - 0.02, 0.64, (out0 + out1) / 2 + 0.02, 0.68, 66, 69, _bear),
    ],
  ],
  'decor_sleigh' => [
    for (final y in [0.12, 0.82]) ...[
      IsoBox(0.05, y, 1.9, y + 0.06, 0, 2, _butter), // 금빛 활주부와 앞 고리
      IsoBox(1.9, y, 1.98, y + 0.06, 0, 14, _butter),
      IsoBox(1.8, y, 1.9, y + 0.06, 12, 15, _butter),
      for (final x in [0.4, 1.4]) IsoBox(x, y, x + 0.06, y + 0.06, 2, 8, _butter),
    ],
    IsoBox(0.1, 0.1, 1.75, 0.9, 8, 24, _red), // 몸통과 금빛 테
    ..._studs(0.1, 0.1, 1.75, 0.9, 14, const [0xF2D27A], per: 6, s: 0.04, zig: 0),
    IsoBox(0.1, 0.1, 1.75, 0.9, 24, 26, _butter),
    IsoBox(0.1, 0.1, 0.45, 0.9, 26, 40, _red), // 높은 등받이
    IsoBox(0.1, 0.1, 0.45, 0.9, 40, 42, _butter),
    IsoBox(1.55, 0.1, 1.75, 0.9, 26, 32, _red), // 앞
    IsoBox(0.45, 0.15, 0.9, 0.85, 26, 29, _green, pattern: _check), // 방석
    ..._gift(0.95, 0.2, 1.28, 0.55, 26, 36, _sky, _white),
    ..._gift(0.98, 0.6, 1.28, 0.86, 26, 33, _green, _red),
    IsoBox(1.3, 0.25, 1.55, 0.75, 26, 40, _bear), // 선물 자루와 빨간 끈
    IsoBox(1.36, 0.4, 1.49, 0.6, 40, 44, _red),
  ],
  'plant_poinsettia' => [
    IsoBox(0.3, 0.3, 0.7, 0.7, 0, 5, _butter), // 금빛 화분, 빨간 띠와 리본
    IsoBox(0.3, 0.3, 0.7, 0.7, 5, 8, _red),
    IsoBox(0.3, 0.3, 0.7, 0.7, 8, 14, _butter),
    IsoBox(0.44, 0.7, 0.56, 0.74, 4, 9, _red),
    IsoBox(0.37, 0.7, 0.44, 0.73, 5, 9, _red),
    IsoBox(0.56, 0.7, 0.63, 0.73, 5, 9, _red),
    IsoBox(0.2, 0.2, 0.8, 0.8, 14, 20, _green),
    for (final (x, y) in [(0.14, 0.14), (0.72, 0.14), (0.14, 0.72), (0.72, 0.72)])
      IsoBox(x, y, x + 0.14, y + 0.14, 20, 22, _green), // 잎 끝
    IsoBox(0.38, 0.38, 0.62, 0.62, 20, 26, _red), // 빨간 잎 두 겹
    IsoBox(0.12, 0.4, 0.38, 0.6, 20, 23, _red),
    IsoBox(0.62, 0.4, 0.88, 0.6, 20, 23, _red),
    IsoBox(0.4, 0.12, 0.6, 0.38, 20, 23, _red),
    IsoBox(0.4, 0.62, 0.6, 0.88, 20, 23, _red),
    IsoBox(0.28, 0.42, 0.72, 0.58, 26, 28, _red),
    IsoBox(0.42, 0.28, 0.58, 0.42, 26, 28, _red),
    IsoBox(0.42, 0.58, 0.58, 0.72, 26, 28, _red),
    IsoBox(0.46, 0.46, 0.5, 0.5, 28, 30, _solid(_butter[1])), // 꽃술
    IsoBox(0.5, 0.5, 0.54, 0.54, 28, 30, _solid(_butter[2])),
  ],
  // 무늬 가구 3차
  'bed_dot' =>_bed(w, d, _wood, _terra, _dots),
  'bed_check' => _bed(w, d, _paleFrame, _sage, _check),
  'bed_stripe' => _bed(w, d, _wood, _sky, _stripe),
  'bed_dot_double' => _bed(w, d, _paleFrame, _butter, _dots),
  'desk_dot' => _desk(w, _sky, _dots),
  'desk_check' => _desk(w, _sage, _check),
  'desk_stripe' => _desk(w, _butter, _stripe),
  'chair_dot' => _chair(_terra, _dots),
  'chair_check' => _chair(_sage, _check),
  'chair_stripe' => _chair(_sky, _stripe),
  'sofa_single_check' => _sofa(w, _sage, _check),
  'sofa_dot' => _sofa(w, _terra, _dots),
  'sofa_check' => _sofa(w, _sky, _check),
  'sofa_stripe' => _sofa(w, _butter, _stripe),
  'table_dot' => _tableSide(_sky, _dots),
  'table_stripe' => _tableCoffee(w, _butter, _stripe),
  'table_check' => _tableDining(w, d, _terra, _check),
  'box_check' => _fabricBoxes(_terra, _check),
  'cabinet_dot' => _cabinet(_sky, _dots),
  'drawer_sage' => [
    IsoBox(0.08, 0.1, w - 0.08, 0.8, 0, 44, _sage),
    IsoBox(0.05, 0.07, w - 0.05, 0.86, 44, 48, _white),
    for (final z in [4.0, 17.0, 30.0]) IsoBox(0.14, 0.8, w - 0.14, 0.84, z, z + 11, _sage), // 서랍 셋
    for (final z in [8.0, 21.0, 34.0]) IsoBox(w / 2 - 0.1, 0.84, w / 2 + 0.1, 0.86, z, z + 3, _white), // 손잡이
    IsoBox(0.3, 0.3, 0.6, 0.55, 48, 52, _butter), // 책
  ],
  'wardrobe_stripe' => _wardrobe(w, _butter, _stripe),
  'lamp_check' => _lampMood(_sage, _check),
  'lamp_stripe' => _lampTable(_sky, _stripe),
  'lamp_dot' => _lampFloor(_terra, _dots),
  'plant_dot' => _plantBush(_terra, _dots),
  'plant_stripe' => _plantFlowers(_butter, _stripe),
  'plant_check' => _plantTree(_sky, _check),
  // 무늬 가구 4차 (하트·꽃무늬·가로 줄무늬)
  'bed_heart' => _bed(w, d, _paleFrame, _terra, _heart),
  'bed_floral' => _bed(w, d, _wood, _lilac, _flower),
  'bed_hstripe' => _bed(w, d, _paleFrame, _sky, _hstripe),
  'desk_heart' => _desk(w, _terra, _heart),
  'desk_floral' => _desk(w, _lilac, _flower),
  'desk_hstripe' => _desk(w, _sky, _hstripe),
  'chair_heart' => _chair(_terra, _heart),
  'chair_floral' => _chair(_lilac, _flower),
  'chair_hstripe' => _chair(_sky, _hstripe),
  'sofa_heart' => _sofa(w, _terra, _heart),
  'sofa_floral' => _sofa(w, _lilac, _flower),
  'sofa_hstripe' => _sofa(w, _sky, _hstripe),
  'table_heart' => _tableSide(_terra, _heart),
  'table_floral' => _tableDining(w, d, _lilac, _flower),
  'table_hstripe' => _tableCoffee(w, _sky, _hstripe),
  'box_heart' => _fabricBoxes(_terra, _heart),
  'cabinet_floral' => _cabinet(_lilac, _flower),
  'wardrobe_hstripe' => _wardrobe(w, _sky, _hstripe),
  'lamp_heart' => _lampMood(_terra, _heart),
  'lamp_floral' => _lampFloor(_lilac, _flower),
  'lamp_hstripe' => _lampTable(_sky, _hstripe),
  'plant_heart' => _plantBush(_terra, _heart),
  'plant_floral' => _plantFlowers(_lilac, _flower),
  'plant_hstripe' => _plantTree(_sky, _hstripe),
  _ => null,
};

/// 그 아이템의 상자들 (R0 기준). 방향이 없는 가구(조명·화분 등)는 null.
List<IsoBox>? isoBoxesFor(ShopItem item, (int, int) footprint) {
  final w = footprint.$1.toDouble(), d = footprint.$2.toDouble();
  final byId = _boxesById(baseIdOf(item.id), w, d);
  if (byId != null) return byId;
  switch (item.slot) {
    case RoomSlot.bed:
      const m = 0.06;
      final frame = const [1, 3, 5].contains(item.variant) ? _paleFrame : _wood;
      final blanket = switch (item.variant) {
        1 => PixelPalette.sky,
        2 => PixelPalette.sage,
        3 => _pink,
        4 => _navy,
        5 => _lav,
        _ => PixelPalette.terracotta,
      };
      return [
        IsoBox(m, m, w - m, d - m, 0, 10, frame),
        IsoBox(m, m, w - m, m + 0.1, 10, 48, frame), // 헤드보드
        IsoBox(m, d - m - 0.08, w - m, d - m, 10, 16, frame), // 발판
        IsoBox(m + 0.04, m + 0.1, w - m - 0.04, 0.8, 10, 22, _cream), // 매트리스
        for (var i = 0; i < footprint.$1; i++) IsoBox(i + 0.2, m + 0.16, i + 0.8, m + 0.5, 22, 27, _cream), // 베개
        IsoBox(m + 0.02, 0.8, w - m - 0.02, d - m - 0.08, 10, 24, blanket), // 이불
        IsoBox(m + 0.02, 0.8, w - m - 0.02, 0.96, 24, 26, _cream), // 이불 접힌 단
      ];
    case RoomSlot.desk:
      final vanity = item.id == 'desk_vanity';
      final ramp = item.variant == 1 || vanity ? _white : (item.variant == 2 ? _walnut : _wood);
      return [
        for (final (x0, x1) in [(0.08, 0.18), (w - 0.18, w - 0.08)])
          for (final (y0, y1) in [(0.12, 0.22), (0.78, 0.88)]) IsoBox(x0, y0, x1, y1, 0, 36, ramp), // 다리
        IsoBox(w - 0.75, 0.22, w - 0.18, 0.78, 16, 36, ramp), // 서랍
        IsoBox(w - 0.54, 0.78, w - 0.4, 0.8, 25, 28, _butter), // 서랍 손잡이
        IsoBox(0.03, 0.07, w - 0.03, 0.93, 36, 41, ramp), // 상판
        IsoBox(0.03, 0.07, w - 0.03, 0.15, 41, 52, ramp), // 뒤쪽 가림판
        IsoBox(0.4, 0.5, 0.52, 0.62, 41, 48, vanity ? _pink : PixelPalette.terracotta), // 머그
        if (vanity) IsoBox(0.45, 0.07, w - 0.45, 0.15, 52, 72, _sky), // 거울
      ];
    case RoomSlot.chair:
      final ramp = item.variant == 1 ? _white : _wood;
      return [
        for (final (x0, x1) in [(0.22, 0.3), (0.7, 0.78)])
          for (final (y0, y1) in [(0.22, 0.3), (0.7, 0.78)]) IsoBox(x0, y0, x1, y1, 0, 20, ramp), // 다리
        IsoBox(0.2, 0.2, 0.8, 0.8, 20, 24, ramp), // 앉는 면
        IsoBox(0.24, 0.3, 0.76, 0.76, 24, 26, item.variant == 1 ? _sage : _terra), // 방석
        IsoBox(0.2, 0.2, 0.8, 0.28, 24, 46, ramp), // 등받이
      ];
    default:
      return null;
  }
}

/// R0 기준 상자를 [r] 방향으로 돌린다. 결과는 돌린 뒤 점유 칸 안의 좌표.
IsoBox rotateBox(IsoBox b, (int, int) footprint, Rot r) {
  final (w, d) = footprint;
  (double, double) turn(double x, double y) => switch (r) {
    Rot.r0 => (x, y),
    Rot.r1 => (y, w - x),
    Rot.r2 => (w - x, d - y),
    Rot.r3 => (d - y, x),
  };
  final (ax, ay) = turn(b.x0, b.y0);
  final (bx, by) = turn(b.x1, b.y1);
  return b._moved(ax < bx ? ax : bx, ay < by ? ay : by, ax < bx ? bx : ax, ay < by ? by : ay);
}

/// 뒤 → 앞 순서 (나중에 그릴수록 앞). 서로 겹치지 않는 상자들이라고 본다.
List<IsoBox> sortBackToFront(List<IsoBox> boxes) {
  const eps = 1e-6;
  bool behind(IsoBox a, IsoBox b) => a.x1 <= b.x0 + eps || a.y1 <= b.y0 + eps || a.z1 <= b.z0 + eps;
  final rest = [...boxes], out = <IsoBox>[];
  while (rest.isNotEmpty) {
    final next = rest.firstWhere(
      (a) => !rest.any((b) => b != a && behind(b, a) && !behind(a, b)),
      orElse: () => rest.first,
    );
    rest.remove(next);
    out.add(next);
  }
  return out;
}

/// (gx, gy)에 놓인 가구를 캔버스(네이티브 512×432 좌표)에 그린다.
/// [antiAlias]를 끄면 가장자리가 번지지 않는다 (tool/draw_furniture_test.dart 가 픽셀 그림을 뽑을 때 쓴다).
void drawIsoBoxes(Canvas c, List<IsoBox> boxes, (int, int) footprint, Rot r, int gx, int gy, {bool antiAlias = true}) {
  Offset p(double x, double y, double z) => IsoGrid.toCanvas(gx + x, gy + y).translate(0, -z);
  for (final b in sortBackToFront([for (final b in boxes) rotateBox(b, footprint, r)])) {
    if (b.shape == IsoShape.ball) {
      _drawBall(c, b, p, antiAlias);
      continue;
    }
    if (b.shape == IsoShape.cyl) {
      _drawCyl(c, b, p, antiAlias);
      continue;
    }
    final faces = [
      ([p(b.x0, b.y1, b.z0), p(b.x1, b.y1, b.z0), p(b.x1, b.y1, b.z1), p(b.x0, b.y1, b.z1)], b.ramp[1]), // 왼쪽
      ([p(b.x1, b.y0, b.z0), p(b.x1, b.y1, b.z0), p(b.x1, b.y1, b.z1), p(b.x1, b.y0, b.z1)], b.ramp[2]), // 오른쪽
      ([p(b.x0, b.y0, b.z1), p(b.x1, b.y0, b.z1), p(b.x1, b.y1, b.z1), p(b.x0, b.y1, b.z1)], b.ramp[0]), // 위
    ];
    final line = Paint()
      ..color = Color(0xFF000000 | b.ramp[3])
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = antiAlias;
    // 무늬: 면마다 (왼쪽 위 모서리, 가로 1칸, 세로 1칸, 가로 길이, 세로 길이, 색). 옆면의 세로는 높이(32px = 1칸).
    const down = Offset(0, 32);
    final h = (b.z1 - b.z0) / 32;
    final ux = p(b.x0 + 1, b.y1, b.z1) - p(b.x0, b.y1, b.z1), uy = p(b.x1, b.y0 + 1, b.z1) - p(b.x1, b.y0, b.z1);
    final marks = b.pattern == null
        ? null
        : [
            (p(b.x0, b.y1, b.z1), ux, down, b.x1 - b.x0, h, b.ink[1]),
            (p(b.x1, b.y0, b.z1), uy, down, b.y1 - b.y0, h, b.ink[2]),
            (p(b.x0, b.y0, b.z1), ux, uy, b.x1 - b.x0, b.y1 - b.y0, b.ink[0]),
          ];
    for (final (i, (pts, color)) in faces.indexed) {
      final path = Path()..addPolygon(pts, true);
      c.drawPath(
        path,
        Paint()
          ..color = Color(0xFF000000 | color)
          ..isAntiAlias = antiAlias,
      );
      if (marks != null) {
        final (o, u, v, a, len, ink) = marks[i];
        final paint = Paint()
          ..color = Color(0xFF000000 | ink)
          ..isAntiAlias = antiAlias;
        _drawPattern(c, b.pattern!, o, u, v, a, len, paint);
      }
      c.drawPath(path, line);
    }
  }
}

/// 둥근 덩어리: 그림자 색 타원 위에 왼쪽 위(광원)로 치우친 밝은 타원 둘, 그리고 테두리.
/// 위아래 덩어리가 살짝 겹쳐 붙어 보이게 세로 반지름을 1.5px 키운다.
void _drawBall(Canvas c, IsoBox b, Offset Function(double, double, double) p, bool antiAlias) {
  final ctr = p((b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, (b.z0 + b.z1) / 2);
  final rx = 16 * ((b.x1 - b.x0) + (b.y1 - b.y0)), ry = (b.z1 - b.z0) / 2 + 1.5;
  Rect oval(double k, double shift) =>
      Rect.fromCenter(center: ctr.translate(-rx * shift, -ry * shift), width: 2 * rx * k, height: 2 * ry * k);
  Paint fill(int color) => Paint()
    ..color = Color(0xFF000000 | color)
    ..isAntiAlias = antiAlias;
  c.drawOval(oval(1, 0), fill(b.ramp[2]));
  c.drawOval(oval(0.86, 0.12), fill(b.ramp[1]));
  c.drawOval(oval(0.5, 0.3), fill(b.ramp[0]));
  c.drawOval(
    oval(1, 0),
    Paint()
      ..color = Color(0xFF000000 | b.ramp[3])
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..isAntiAlias = antiAlias,
  );
}

/// 원기둥: 바닥 범위에 꼭 맞는 원(화면에서는 가로:세로 2:1 타원)을 세운다.
/// 옆면은 가운데를 기준으로 왼쪽이 밝고(ramp[1]) 오른쪽이 어둡다(ramp[2]). 윗면은 ramp[0].
void _drawCyl(Canvas c, IsoBox b, Offset Function(double, double, double) p, bool antiAlias) {
  final cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2;
  final top = p(cx, cy, b.z1), bottom = p(cx, cy, b.z0);
  // 반지름 r칸인 원은 화면에서 가로 32·√2·r, 세로 그 절반이다 (r = 범위 폭의 절반, 가로·세로 평균)
  final rx = 32 * 1.41421356 * ((b.x1 - b.x0) + (b.y1 - b.y0)) / 4, ry = rx / 2;
  final topOval = Rect.fromCenter(center: top, width: 2 * rx, height: 2 * ry);
  final side = Path.combine(
    PathOperation.union,
    Path()..addRect(Rect.fromLTRB(top.dx - rx, top.dy, top.dx + rx, bottom.dy)),
    Path()..addOval(Rect.fromCenter(center: bottom, width: 2 * rx, height: 2 * ry)),
  );
  Paint fill(int color) => Paint()
    ..color = Color(0xFF000000 | color)
    ..isAntiAlias = antiAlias;
  final line = Paint()
    ..color = Color(0xFF000000 | b.ramp[3])
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1
    ..isAntiAlias = antiAlias;
  c.drawPath(side, fill(b.ramp[2]));
  c.save();
  // 자르는 선도 번지지 않게 (픽셀 그림은 팔레트 색만 써야 한다)
  c.clipRect(Rect.fromLTRB(top.dx - rx - 2, top.dy - ry - 2, top.dx, bottom.dy + ry + 2), doAntiAlias: antiAlias);
  c.drawPath(side, fill(b.ramp[1]));
  c.restore();
  c.drawPath(side, line);
  c.drawOval(topOval, fill(b.ramp[0]));
  c.drawOval(topOval, line);
}

/// 면 하나에 무늬를 찍는다. 면 안의 점 (s, t)는 [o] + [u]·s + [v]·t 이고, 범위는 0~[a], 0~[b] (단위: 칸).
void _drawPattern(Canvas c, BoxPattern pattern, Offset o, Offset u, Offset v, double a, double b, Paint paint) {
  void cell(double s0, double t0, double s1, double t1) {
    s0 = s0.clamp(0, a);
    s1 = s1.clamp(0, a);
    t0 = t0.clamp(0, b);
    t1 = t1.clamp(0, b);
    if (s1 - s0 < 0.02 || t1 - t0 < 0.02) return;
    Offset at(double s, double t) => o + u * s + v * t;
    c.drawPath(Path()..addPolygon([at(s0, t0), at(s1, t0), at(s1, t1), at(s0, t1)], true), paint);
  }

  switch (pattern) {
    case BoxPattern.dots:
      const step = 0.3, size = 0.12;
      for (var j = 0; j * step < b; j++) {
        for (var s = j.isEven ? 0.06 : 0.21; s < a; s += step) {
          cell(s, j * step + 0.06, s + size, j * step + 0.06 + size);
        }
      }
    case BoxPattern.check:
      const step = 0.2;
      for (var j = 0; j * step < b; j++) {
        for (var i = 0; i * step < a; i++) {
          if ((i + j).isOdd) cell(i * step, j * step, (i + 1) * step, (j + 1) * step);
        }
      }
    case BoxPattern.stripe:
      const step = 0.3, size = 0.12;
      for (var s = 0.09; s < a; s += step) {
        cell(s, 0, s + size, b);
      }
    case BoxPattern.brick:
      // 가로 줄눈과, 줄마다 반 장씩 엇갈린 세로 줄눈
      const row = 0.22, joint = 0.05, brick = 0.34;
      for (var j = 0; j * row < b; j++) {
        final t = j * row;
        cell(0, t, a, t + joint);
        for (var s = j.isEven ? 0.12 : 0.29; s < a; s += brick) {
          cell(s, t, s + joint, t + row);
        }
      }
    case BoxPattern.hstripe:
      const step = 0.25, size = 0.1;
      for (var t = 0.08; t < b; t += step) {
        cell(0, t, a, t + size);
      }
    case BoxPattern.heart || BoxPattern.flower:
      // 3×3 칸짜리 작은 그림을 엇갈려 찍는다. 면 밖으로 잘리는 것은 찍지 않는다.
      const q = 0.08, step = 0.42;
      final rows = pattern == BoxPattern.heart
          ? const [[0, 2], [0, 1, 2], [1]] // 하트
          : const [[1], [0, 2], [1]]; // 꽃잎 넷
      for (var j = 0; j * step + 0.05 + q * 3 <= b + 0.01; j++) {
        for (var s = j.isEven ? 0.06 : 0.27; s + q * 3 <= a + 0.01; s += step) {
          final t = j * step + 0.05;
          for (final (r, cols) in rows.indexed) {
            for (final k in cols) {
              cell(s + k * q, t + r * q, s + (k + 1) * q, t + (r + 1) * q);
            }
          }
        }
      }
  }
}
