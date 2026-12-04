import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Data FFT datang sekitar 20 kali per detik. Nilai bar dihaluskan oleh
/// Ticker setiap frame (60 fps) dan hanya CustomPaint yang digambar ulang,
/// tanpa setState, jadi UI lain tidak ikut dibangun ulang.
class VisualizerView extends StatefulWidget {
  const VisualizerView({
    super.key,
    required this.sessionId,
    required this.color,
    this.bars = 40,
  });

  final int sessionId;
  final Color color;
  final int bars;

  @override
  State<VisualizerView> createState() => _VisualizerViewState();
}

class _VisualizerViewState extends State<VisualizerView>
    with SingleTickerProviderStateMixin {
  static const _method = MethodChannel('music/visualizer');
  static const _events = EventChannel('music/visualizer/data');

  late final Ticker _ticker;
  late List<double> _target;
  late List<double> _levels;
  final _repaint = ValueNotifier<int>(0);
  StreamSubscription<dynamic>? _sub;

  @override
  void initState() {
    super.initState();
    _target = List.filled(widget.bars, 0);
    _levels = List.filled(widget.bars, 0);
    _ticker = createTicker(_onTick)..start();
    _sub = _events.receiveBroadcastStream().listen((data) {
      _target = _toBars(data as Uint8List, widget.bars);
    });
    _method.invokeMethod('start', {'sessionId': widget.sessionId});
  }

  @override
  void didUpdateWidget(covariant VisualizerView old) {
    super.didUpdateWidget(old);
    if (old.sessionId != widget.sessionId) {
      _method.invokeMethod('start', {'sessionId': widget.sessionId});
    }
  }

  void _onTick(Duration _) {
    var moved = false;
    for (var i = 0; i < _levels.length; i++) {
      final t = _target[i];
      final c = _levels[i];
      // Naik cepat, turun pelan, supaya bar terasa hidup tapi tidak bergetar.
      final k = t > c ? 0.55 : 0.1;
      final next = c + (t - c) * k;
      if ((next - c).abs() > 0.001) {
        _levels[i] = next;
        moved = true;
      }
    }
    if (moved) _repaint.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _sub?.cancel();
    _repaint.dispose();
    _method.invokeMethod('stop');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BarsPainter(_levels, widget.color, _repaint),
      ),
    );
  }
}

/// Format FFT Android: indeks 0 dan 1 adalah DC dan Nyquist,
/// lalu pasangan (real, imajiner) untuk setiap bin frekuensi.
List<double> _toBars(Uint8List fft, int count) {
  final maxBin = fft.length ~/ 2 - 1;
  final out = List<double>.filled(count, 0);
  if (maxBin < 1) return out;

  for (var b = 0; b < count; b++) {
    final from = max(1, pow(maxBin, b / count).floor());
    final to = max(from + 1, pow(maxBin, (b + 1) / count).floor());

    var sum = 0.0;
    var n = 0;
    for (var k = from; k < to && k <= maxBin; k++) {
      final re = fft[2 * k].toSigned(8).toDouble();
      final im = fft[2 * k + 1].toSigned(8).toDouble();
      sum += sqrt(re * re + im * im);
      n++;
    }
    final mag = n == 0 ? 0.0 : (sum / n / 128).clamp(0.0, 1.0);
    out[b] = sqrt(mag);
  }
  return out;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter(this.levels, this.color, Listenable repaint)
      : super(repaint: repaint);

  final List<double> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.9);
    final n = levels.length;
    final slot = size.width / n;
    final w = slot * 0.6;

    for (var i = 0; i < n; i++) {
      final h = max(4.0, levels[i] * size.height);
      final x = i * slot + (slot - w) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, w, h),
          Radius.circular(w / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => old.color != color;
}