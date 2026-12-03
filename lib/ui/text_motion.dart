import 'dart:async';
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as m show Text;

import '../theme/tokens.dart';
import 'motion.dart';

/// 글자 애니메이션 모음. '동작 줄이기'가 켜져 있으면 모두 끝난 모습으로 바로 보인다.

// ───────── 숫자 세기 ─────────

/// 숫자가 [from]에서 [value]까지 차르륵 올라간다. [from]이 없으면 처음엔 그대로 보이고, 값이 바뀔 때만 센다.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.from, required this.format, this.style});
  final int value;
  final int? from;
  final String Function(int) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return Text(format(value), style: style);
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: from, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, n, _) => Text(format(n), style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
    );
  }
}

// ───────── 문장 돌리기 ─────────

/// [lines]를 [every]마다 하나씩 바꿔 보여 준다. 새 문장은 아래에서 올라오고 옛 문장은 위로 사라진다.
class WordRotator extends StatefulWidget {
  const WordRotator({super.key, required this.lines, required this.builder, this.every = const Duration(seconds: 6)});
  final List<String> lines;
  final Widget Function(String line) builder;
  final Duration every;

  @override
  State<WordRotator> createState() => _WordRotatorState();
}

class _WordRotatorState extends State<WordRotator> {
  Timer? _timer;
  var _i = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _timer?.cancel();
    _timer = AppMotion.reduced(context) ? null : Timer.periodic(widget.every, (_) => setState(() => _i++));
  }

  @override
  void didUpdateWidget(WordRotator old) {
    super.didUpdateWidget(old);
    if (old.lines.first != widget.lines.first) _i = 0; // 상황이 바뀌면 그 상황의 첫 문장부터
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.lines[_i % widget.lines.length];
    return AnimatedSwitcher(
      duration: Motion.normal,
      switchInCurve: Motion.curve,
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, ?current]),
      transitionBuilder: (child, a) {
        final entering = child.key == ValueKey(line);
        return FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: Offset(0, entering ? 0.4 : -0.4), end: Offset.zero).animate(a),
            child: child,
          ),
        );
      },
      child: KeyedSubtree(key: ValueKey(line), child: widget.builder(line)),
    );
  }
}

// ───────── 글자 튀어오르기 ─────────

/// 글자가 하나씩 아래에서 톡 튀어 오른다. 축하 제목용 (한 줄짜리 짧은 글).
class SplitLetters extends StatelessWidget {
  const SplitLetters(this.text, {super.key, this.style, this.delay = Duration.zero});
  final String text;
  final TextStyle? style;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final chars = text.characters.toList();
    if (AppMotion.reduced(context)) return Text(text, style: style);
    const each = Duration(milliseconds: 45), one = Duration(milliseconds: 520);
    final total = delay + each * chars.length + one;
    // 보이지 않는 원문이 자리를 잡고 화면 낭독기에 읽힌다. 튀어 오르는 글자는 그 위에 그린다
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(opacity: 0, child: Text(text, style: style)),
        ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, c) in chars.indexed)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: total,
                  curve: Interval(
                    (delay + each * i).inMilliseconds / total.inMilliseconds,
                    (delay + each * i + one).inMilliseconds / total.inMilliseconds,
                    curve: Curves.easeOutBack,
                  ),
                  builder: (_, v, child) => Opacity(
                    opacity: v.clamp(0, 1),
                    child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
                  ),
                  child: m.Text(c, style: style),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────── 형광펜 ─────────

/// [text] 안의 [marks] 낱말 뒤에 형광펜이 왼쪽에서 오른쪽으로 칠해진다.
class MarkerText extends StatelessWidget {
  const MarkerText(
    this.text, {
    super.key,
    required this.marks,
    this.style,
    this.delay = const Duration(milliseconds: 350),
  });
  final String text;
  final List<String> marks;
  final TextStyle? style;
  final Duration delay;

  static const color = Color(0x66F2C14E); // 노란 형광펜 (글자가 비치게 반투명)

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    final reduced = AppMotion.reduced(context);
    final spans = <InlineSpan>[];
    var rest = text, n = 0;
    while (rest.isNotEmpty) {
      final hits = [for (final m in marks) (rest.indexOf(m), m)].where((h) => h.$1 >= 0).toList()
        ..sort((a, b) => a.$1.compareTo(b.$1));
      if (hits.isEmpty) {
        spans.add(TextSpan(text: keepWords(rest)));
        break;
      }
      final (at, word) = hits.first;
      if (at > 0) spans.add(TextSpan(text: keepWords(rest.substring(0, at))));
      final wait = delay + const Duration(milliseconds: 250) * n++;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: _Marked(word: word, style: base, wait: reduced ? null : wait),
        ),
      );
      rest = rest.substring(at + word.length);
    }
    return m.Text.rich(
      TextSpan(style: base, children: spans),
      semanticsLabel: text,
    );
  }
}

class _Marked extends StatelessWidget {
  const _Marked({required this.word, required this.style, required this.wait});
  final String word;
  final TextStyle style;

  /// null 이면 처음부터 다 칠해져 있다
  final Duration? wait;

  @override
  Widget build(BuildContext context) {
    const paint = Duration(milliseconds: 420);
    final total = (wait ?? Duration.zero) + paint;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: wait == null ? 1 : 0, end: 1),
      duration: total,
      curve: Interval((wait ?? Duration.zero).inMilliseconds / total.inMilliseconds, 1, curve: Curves.easeOut),
      builder: (_, v, child) => CustomPaint(painter: _MarkerPainter(v), child: child),
      child: m.Text(keepWords(word), style: style),
    );
  }
}

class _MarkerPainter extends CustomPainter {
  _MarkerPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    // 글자 아래쪽 절반쯤만 칠해 손으로 그은 형광펜처럼
    final r = Rect.fromLTWH(-2, size.height * 0.45, (size.width + 4) * v, size.height * 0.5);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)), Paint()..color = MarkerText.color);
  }

  @override
  bool shouldRepaint(_MarkerPainter old) => old.v != v;
}

// ───────── 밑줄 긋기 ─────────

/// [on]이 되면 [child] 아래에 밑줄이 왼쪽에서 오른쪽으로 그어지고, 꺼지면 거꾸로 지워진다.
/// 처음 그릴 때는 긋지 않고 지금 상태 그대로 보인다.
class UnderlineDraw extends StatelessWidget {
  const UnderlineDraw({super.key, required this.on, required this.child, this.color = AppColors.sage});
  final bool on;
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: AppMotion.reduced(context) ? Duration.zero : const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
    builder: (_, v, child) => CustomPaint(foregroundPainter: _UnderlinePainter(v, color), child: child),
    child: child,
  );
}

class _UnderlinePainter extends CustomPainter {
  _UnderlinePainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (v == 0) return;
    final y = size.height - 1;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width * v, y),
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.v != v || old.color != color;
}

// ───────── 타자기 ─────────

/// 글자가 한 자씩 찍힌다. 자리는 처음부터 다 잡아 두어 줄이 출렁이지 않는다.
class Typewriter extends StatelessWidget {
  const Typewriter(this.text, {super.key, this.style, this.textAlign, this.delay = const Duration(milliseconds: 150)});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final chars = keepWords(text).characters.toList();
    final reduced = AppMotion.reduced(context);
    final type = Duration(milliseconds: 55 * chars.length);
    final total = delay + type;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduced ? 1 : 0, end: 1),
      duration: total,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1),
      builder: (context, v, _) {
        final n = (chars.length * v).round();
        final base = style ?? DefaultTextStyle.of(context).style;
        // 투명한 원문이 자리를 잡고 낭독기에 읽힌다. 찍힌 글자는 같은 자리에 겹쳐 그린다
        return Stack(
          children: [
            Opacity(opacity: 0, child: Text(text, style: base, textAlign: textAlign)),
            ExcludeSemantics(
              child: m.Text.rich(
                TextSpan(
                  style: base,
                  children: [
                    TextSpan(text: chars.take(n).join()),
                    TextSpan(text: chars.skip(n).join(), style: const TextStyle(color: Colors.transparent)),
                  ],
                ),
                textAlign: textAlign,
              ),
            ),
          ],
        );
      },
    );
  }
}

// ───────── 흐림에서 또렷하게 ─────────

/// 흐릿하게 시작해 또렷해지며 나타난다. 새로 열린 아이템을 보여 줄 때.
class BlurReveal extends StatelessWidget {
  const BlurReveal({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (AppMotion.reduced(context)) return child;
    const one = Duration(milliseconds: 700);
    final total = delay + one;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: Curves.easeOut),
      builder: (_, v, child) {
        final sigma = 10 * (1 - v);
        return Opacity(
          opacity: v,
          child: sigma < 0.05
              ? child
              : ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: child,
                ),
        );
      },
      child: child,
    );
  }
}
