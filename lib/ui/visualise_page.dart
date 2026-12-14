import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app_controller.dart';
import 'pixel_field.dart';
import 'spill.dart';

typedef ShaderLoader = Future<ui.FragmentProgram> Function();

Future<ui.FragmentProgram> loadSpillShader() => ui.FragmentProgram.fromAsset('shaders/spill.frag');

/// The noise as a picture: noise-driven pixels with a flowing gasoline-spill
/// palette where values are high. Tap to pause sound and picture (it turns
/// brass monochrome); tap again to resume. Runs only while visible,
/// in the foreground and playing, at up to 30 frames per second.
class VisualisePage extends StatefulWidget {
  final AppController c;

  /// Flow time for the tab bar colours, or null when it should look normal.
  final ValueNotifier<double?> chrome;
  final ShaderLoader loadShader;

  const VisualisePage(this.c, {super.key, required this.chrome, this.loadShader = loadSpillShader});

  @override
  State<VisualisePage> createState() => _VisualisePageState();
}

class _VisualisePageState extends State<VisualisePage> with SingleTickerProviderStateMixin {
  static const _frame = Duration(microseconds: 33333); // 30 fps
  static const _chromeFrame = Duration(milliseconds: 100); // 10 fps

  late final Ticker _ticker = createTicker(_onTick);
  late final AppLifecycleListener _lifecycle;
  ui.FragmentShader? _shader;

  PixelField? _field;
  ui.Image? _image;
  bool _decoding = false;

  bool _visible = true;
  bool _resumed = true;
  double _time = 0;
  Duration _lastTick = Duration.zero;
  Duration _lastFrame = -_frame;
  Duration _lastChrome = -_chromeFrame;

  AppController get c => widget.c;
  bool get _running => _visible && _resumed && c.playing;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (s) {
      _resumed = s == AppLifecycleState.resumed;
      _update();
    });
    c.addListener(_update);
    c.loops.addListener(_onLoops);
    widget.loadShader().then((p) {
      if (!mounted) return;
      setState(() => _shader = p.fragmentShader());
    }).catchError((Object e) {
      debugPrint('spill shader unavailable, drawing without it: $e');
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _update();
  }

  @override
  void dispose() {
    c.removeListener(_update);
    c.loops.removeListener(_onLoops);
    _lifecycle.dispose();
    _ticker.dispose();
    _shader?.dispose();
    _image?.dispose();
    super.dispose();
  }

  void _onLoops() {
    final pair = c.loops.value;
    final f = _field;
    if (pair == null || f == null) return;
    f.setPools([pair.left, ?pair.right]);
    if (!_running) _upload();
  }

  /// Starts or stops the frame loop to match visibility, lifecycle and playback.
  void _update() {
    if (_running) {
      if (!_ticker.isActive) {
        _lastTick = Duration.zero;
        _lastFrame = -_frame;
        _ticker.start();
      }
    } else {
      if (_ticker.isActive) _ticker.stop();
      _whenNotBuilding(() {
        if (!mounted) return;
        widget.chrome.value = null;
        setState(() {}); // redraw once, monochrome
      });
    }
  }

  /// Runs [f] now, or after this frame if widgets are being built (the tab
  /// bar listens to [VisualisePage.chrome] and can't rebuild mid-build).
  void _whenNotBuilding(VoidCallback f) {
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => f());
    } else {
      f();
    }
  }

  void _onTick(Duration elapsed) {
    _time += (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (elapsed - _lastChrome >= _chromeFrame) {
      _lastChrome = elapsed;
      widget.chrome.value = _time;
    }
    if (elapsed - _lastFrame < _frame) return;
    _lastFrame = elapsed;
    _field?.step();
    _upload();
  }

  void _ensureField(Size size) {
    final (w, h) = PixelField.gridFor(size.width, size.height);
    final f = _field;
    if (f != null && f.width == w && f.height == h) return;
    _field = PixelField(w, h);
    final pair = c.loops.value;
    if (pair != null) _field!.setPools([pair.left, ?pair.right]);
    scheduleMicrotask(_upload);
  }

  void _upload() {
    final f = _field;
    if (f == null || _decoding || !f.hasNoise) return;
    _decoding = true;
    ui.decodeImageFromPixels(f.toRgba(), f.width, f.height, ui.PixelFormat.rgba8888, (img) {
      _decoding = false;
      if (!mounted) {
        img.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = img;
      });
    });
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: const Key('visualiser'),
        behavior: HitTestBehavior.opaque,
        onTap: c.togglePlay,
        child: LayoutBuilder(builder: (context, constraints) {
          _ensureField(constraints.biggest);
          final mono = !_running;
          final shader = _shader;
          final image = _image;
          final palette = SpillPalette.byId(c.palette);
          return CustomPaint(
            size: constraints.biggest,
            painter: shader != null && image != null
                ? _ShaderPainter(shader, image, _field!, _time, mono, palette)
                : _CellPainter(_field!, _time, mono, palette),
          );
        }),
      );
}

class _ShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final ui.Image image;
  final PixelField field;
  final double time;
  final bool mono;
  final SpillPalette palette;

  _ShaderPainter(this.shader, this.image, this.field, this.time, this.mono, this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    var i = 0;
    void f(double v) => shader.setFloat(i++, v);
    f(size.width);
    f(size.height);
    f(field.width.toDouble());
    f(field.height.toDouble());
    f(time);
    f(mono ? 1 : 0);
    for (final c in [monoDark, monoLight]) {
      f(c.r);
      f(c.g);
      f(c.b);
    }
    for (final v in [palette.a, palette.b, palette.c, palette.d]) {
      v.forEach(f);
    }
    shader.setImageSampler(0, image);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_ShaderPainter old) => true;
}

/// Fallback when the shader can't be used: draws each cell in Dart.
class _CellPainter extends CustomPainter {
  final PixelField field;
  final double time;
  final bool mono;
  final SpillPalette palette;

  _CellPainter(this.field, this.time, this.mono, this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / field.width, chh = size.height / field.height;
    final aspect = size.width / size.height;
    final paint = Paint();
    for (var y = 0; y < field.height; y++) {
      for (var x = 0; x < field.width; x++) {
        final v = field.values[y * field.width + x];
        final cx = (x + 0.5) / field.width, cy = (y + 0.5) / field.height;
        final oil = mono ? Colors.black : spillColor(cx * aspect, cy, time, palette);
        paint.color = pixelColor(v, oil, mono: mono);
        canvas.drawRect(Rect.fromLTWH(x * cw, y * chh, cw + 0.5, chh + 0.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CellPainter old) => true;
}
