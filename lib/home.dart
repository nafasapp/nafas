import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core.dart';
import 'sheets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TickerProviderStateMixin {
  static const _restT = 0.43;
  static const _fade = Duration(milliseconds: 400);

  late final _breath = AnimationController(vsync: this, value: _restT);
  late final _idle = AnimationController(vsync: this, duration: const Duration(seconds: 4), value: 0.5)
    ..repeat(reverse: true);
  late final AppLifecycleListener _life;

  bool _running = false, _settling = false;
  int _step = 0, _cyclesLeft = 0, _planned = 0;
  DateTime _start = DateTime.now(), _phaseStart = DateTime.now();
  Timer? _phaseTimer, _ticker;

  BreathPattern get _pattern => store.pattern;
  BreathStep get _current => _pattern.steps[_step];
  double get _elapsed => DateTime.now().difference(_start).inMilliseconds / 1000;
  int get _phaseLeft =>
      math.max(1, (_current.seconds - DateTime.now().difference(_phaseStart).inMilliseconds / 1000).ceil());

  /// Orb expansion from 0 (empty lungs) to 1 (full); a slow pulse while idle.
  double get _t =>
      _running || _settling ? _breath.value : 0.38 + 0.10 * Curves.easeInOut.transform(_idle.value);

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onHide: () => _finish(show: false));
    Native.init().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _phaseTimer?.cancel();
    _ticker?.cancel();
    _life.dispose();
    _breath.dispose();
    _idle.dispose();
    super.dispose();
  }

  // Session flow ---------------------------------------------------------------

  void _startSession() {
    HapticFeedback.mediumImpact();
    final p = _pattern;
    _idle.stop();
    _breath.value = _t;
    _running = true;
    _settling = false;
    _cyclesLeft = math.max(1, (store.minutes * 60 / p.cycle).round());
    _planned = _cyclesLeft * p.cycle;
    _start = DateTime.now();
    _step = -1;
    Native.keepAwake(true);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
    _nextStep();
  }

  void _nextStep() {
    if (!_running) return;
    final steps = _pattern.steps;
    if (++_step >= steps.length) {
      _step = 0;
      if (--_cyclesLeft <= 0) {
        _finish();
        return;
      }
    }
    final s = steps[_step];
    final d = Duration(seconds: s.seconds);
    _phaseStart = DateTime.now();
    if (s.phase == Phase.inhale) _breath.animateTo(1, duration: d, curve: Curves.easeInOut);
    if (s.phase == Phase.exhale) _breath.animateTo(0, duration: d, curve: Curves.easeInOut);
    if (store.haptics && Native.haptics) Native.breath(s.phase, s.seconds);
    _phaseTimer = Timer(d, _nextStep);
    setState(() {});
  }

  void _finish({bool show = true}) {
    if (!_running) return;
    _phaseTimer?.cancel();
    _ticker?.cancel();
    Native.stop();
    Native.keepAwake(false);
    final secs = _elapsed.round();
    setState(() {
      _running = false;
      _settling = true;
    });
    _breath.animateTo(_restT, duration: const Duration(milliseconds: 900), curve: Curves.easeOut).whenComplete(() {
      if (!mounted || _running) return;
      _settling = false;
      _idle
        ..value = 0.5
        ..repeat(reverse: true);
    });
    if (secs < 10) return;
    HapticFeedback.mediumImpact();
    store.record(secs);
    if (show) showDone(context, secs, _pattern);
  }

  // UI -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final p = _pattern;
    return Scaffold(
      body: Container(
        constraints: const BoxConstraints.expand(),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF111A3A), Color(0xFF05070F)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                SizedBox(
                  height: 56,
                  child: AnimatedSwitcher(duration: _fade, child: _running ? _clock() : _topBar(p)),
                ),
                Expanded(child: _orb(p)),
                SizedBox(height: 72, child: Center(child: _caption(p))),
                AnimatedSize(
                  duration: _fade,
                  curve: Curves.easeInOut,
                  child: AnimatedSwitcher(
                    duration: _fade,
                    child: _running ? _sessionControls() : _idleControls(p),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _clock() {
    final left = math.max(0, (_planned - _elapsed).ceil());
    return Center(
      key: const ValueKey('clock'),
      child: Text(
        '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
        style: const TextStyle(fontSize: 17, color: Colors.white60, fontFeatures: [FontFeature.tabularFigures()]),
      ),
    );
  }

  Widget _topBar(BreathPattern p) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Row(
      key: const ValueKey('bar'),
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: p.colors)),
        ),
        const SizedBox(width: 10),
        Text(
          context.tr('brand'),
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w300, letterSpacing: rtl ? 0 : 2.5),
        ),
        const Spacer(),
        _roundButton(Icons.bar_chart_rounded, context.tr('practice'), () => showStats(context)),
        const SizedBox(width: 10),
        _roundButton(
          Icons.tune_rounded,
          context.tr('settings'),
          () => showSettings(context).then((_) => setState(() {})),
        ),
      ],
    );
  }

  Widget _roundButton(IconData icon, String label, VoidCallback onTap) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.white.withValues(alpha: 0.07),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 42, height: 42, child: Icon(icon, size: 20, color: Colors.white70)),
          ),
        ),
      );

  Widget _orb(BreathPattern p) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: p.colors[0]),
      duration: _fade,
      builder: (context, a, _) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: p.colors[1]),
        duration: _fade,
        builder: (context, b, _) => AnimatedBuilder(
          animation: Listenable.merge([_breath, _idle]),
          builder: (context, _) => CustomPaint(
            painter: OrbPainter(_t, a ?? p.colors[0], b ?? p.colors[1]),
            child: SizedBox.expand(
              child: Center(
                child: _running
                    ? Text(
                        '$_phaseLeft',
                        style: TextStyle(
                          fontSize: 56,
                          fontWeight: FontWeight.w300,
                          color: kInk.withValues(alpha: 0.75),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _caption(BreathPattern p) {
    final text = _running
        ? context.tr(switch (_current.phase) {
            Phase.inhale => 'inhale',
            Phase.exhale => 'exhale',
            _ => 'hold',
          })
        : context.tr('p_${p.id}_d');
    return AnimatedSwitcher(
      duration: _fade,
      child: Text(
        text,
        key: ValueKey(text),
        textAlign: TextAlign.center,
        style: _running
            ? const TextStyle(fontSize: 28, fontWeight: FontWeight.w300)
            : const TextStyle(fontSize: 15, color: Colors.white60, height: 1.4),
      ),
    );
  }

  Widget _idleControls(BreathPattern p) {
    return Column(
      key: const ValueKey('idle'),
      children: [
        Row(
          children: [
            for (final q in patterns) ...[
              if (q != patterns.first) const SizedBox(width: 8),
              Expanded(child: _patternChip(q, q.id == p.id)),
            ],
          ],
        ),
        const SizedBox(height: 14),
        _durationPicker(),
        const SizedBox(height: 18),
        Semantics(
          button: true,
          child: GestureDetector(
            onTap: _startSession,
            child: Container(
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: LinearGradient(colors: p.colors)),
              child: Text(
                context.tr('start'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: kInk),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _footer(),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _patternChip(BreathPattern q, bool selected) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => store.pattern = q);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: selected ? 0.11 : 0.04),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? q.colors[0].withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Column(
            children: [
              Text(
                context.tr('p_${q.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : Colors.white70,
                ),
              ),
              const SizedBox(height: 3),
              Text(q.rhythm, style: const TextStyle(fontSize: 12, color: Colors.white38)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _durationPicker() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final m in durations)
            Expanded(
              child: Semantics(
                button: true,
                selected: store.minutes == m,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => store.minutes = m);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: store.minutes == m ? Colors.white.withValues(alpha: 0.12) : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      context.tr('min', m),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: store.minutes == m ? Colors.white : Colors.white54,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _footer() {
    if (store.sessions == 0) return const SizedBox(height: 20);
    return GestureDetector(
      onTap: () => showStats(context),
      child: SizedBox(
        height: 20,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.local_fire_department_rounded, size: 16, color: Color(0xFFFDBA74)),
            const SizedBox(width: 4),
            Text('${store.streak}',
                style: const TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w600)),
            const Text('   ·   ', style: TextStyle(color: Colors.white24)),
            Text(context.tr('week', store.weekMinutes), style: const TextStyle(fontSize: 13, color: Colors.white54)),
          ],
        ),
      ),
    );
  }

  Widget _sessionControls() {
    return Column(
      key: const ValueKey('session'),
      children: [
        Text(
          context.tr(store.haptics && Native.haptics ? 'hint_h' : 'hint'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.white38, height: 1.4),
        ),
        const SizedBox(height: 20),
        TextButton(
          onPressed: _finish,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white70,
            backgroundColor: Colors.white.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
            shape: const StadiumBorder(),
          ),
          child: Text(context.tr('end'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// A soft glowing orb with two halo rings; [t] drives its size.
class OrbPainter extends CustomPainter {
  OrbPainter(this.t, this.a, this.b);
  final double t;
  final Color a, b;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final unit = math.min(size.width, size.height) / 2;
    final r = unit * (0.36 + 0.34 * t);

    final glowRect = Rect.fromCircle(center: c, radius: r * 2);
    canvas.drawCircle(
      c,
      r * 2,
      Paint()
        ..shader = RadialGradient(colors: [a.withValues(alpha: 0.30), b.withValues(alpha: 0)]).createShader(glowRect),
    );

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(c, r * 1.18 + unit * 0.04 * t, ring..color = Colors.white.withValues(alpha: 0.10 + 0.10 * t));
    canvas.drawCircle(c, r * 1.40 + unit * 0.08 * t, ring..color = Colors.white.withValues(alpha: 0.04 + 0.06 * t));

    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b])
            .createShader(rect),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.45),
          radius: 0.85,
          colors: [Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(OrbPainter old) => old.t != t || old.a != a || old.b != b;
}
