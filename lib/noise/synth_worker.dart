import 'dart:async';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'noise_settings.dart';
import 'synth.dart';

/// One loop to compute.
class SynthJob {
  final NoiseSettings settings;
  final int sampleRate;
  final int n;
  final int seed;
  const SynthJob(this.settings, {required this.sampleRate, required this.n, required this.seed});
}

/// A long-lived isolate that computes loops. While one job runs, a newer
/// request replaces the waiting one ("latest wins"), so slider drags skip the
/// states in between.
class SynthWorker {
  final Isolate _isolate;
  final SendPort _inbox;
  final ReceivePort _replies;

  /// Loops computed so far.
  int computations = 0;

  Completer<Int16List?>? _running;
  (SynthJob, Completer<Int16List?>)? _waiting;

  SynthWorker._(this._isolate, this._inbox, this._replies);

  static Future<SynthWorker> spawn() async {
    final replies = ReceivePort();
    final inbox = Completer<SendPort>();
    SynthWorker? worker;
    // The first message is the worker's inbox; the rest are results.
    replies.listen((m) => inbox.isCompleted ? worker!._onReply(m) : inbox.complete(m as SendPort));
    final isolate = await Isolate.spawn(_main, replies.sendPort, debugName: 'synth');
    return worker = SynthWorker._(isolate, await inbox.future, replies);
  }

  /// Computes [job]. Completes with null if a newer request replaced it
  /// before it started.
  Future<Int16List?> request(SynthJob job) {
    final done = Completer<Int16List?>();
    if (_running == null) {
      _running = done;
      _inbox.send(job);
    } else {
      _waiting?.$2.complete(null);
      _waiting = (job, done);
    }
    return done.future;
  }

  void _onReply(dynamic message) {
    final (count, data) = message as (int, TransferableTypedData);
    computations = count;
    _running?.complete(data.materialize().asInt16List());
    _running = null;
    final next = _waiting;
    _waiting = null;
    if (next != null) {
      _running = next.$2;
      _inbox.send(next.$1);
    }
  }

  void dispose() {
    _waiting?.$2.complete(null);
    _running?.complete(null);
    _replies.close();
    _isolate.kill(priority: Isolate.immediate);
  }

  static void _main(SendPort out) {
    final inbox = ReceivePort();
    out.send(inbox.sendPort);
    var count = 0;
    inbox.listen((message) {
      final job = message as SynthJob;
      final data = synthesize(job.settings, sampleRate: job.sampleRate, n: job.n, seed: job.seed);
      count++;
      out.send((count, TransferableTypedData.fromList([data])));
    });
  }
}

/// A finished loop, or a left/right pair in Multi.
class LoopPair {
  final int generation;
  final NoiseSettings settings;
  final Int16List left;
  final Int16List? right;
  const LoopPair(this.generation, this.settings, this.left, this.right);
}

/// Something that turns settings into loops; [LoopSynth] in the app.
abstract class LoopSource {
  /// Loops for [settings]. Completes with null when a newer request
  /// replaced this one.
  Future<LoopPair?> request(NoiseSettings settings, int sampleRate);
  void dispose();
}

/// Computes loops for both channels on two workers in parallel. Only the
/// newest request yields a result; older ones complete with null.
class LoopSynth implements LoopSource {
  final SynthWorker _left;
  final SynthWorker _right;
  final int lengthLeft;
  final int lengthRight;
  final _seeds = Random();
  int _generation = 0;

  LoopSynth(this._left, this._right, {this.lengthLeft = loopLengthLeft, this.lengthRight = loopLengthRight});

  static Future<LoopSynth> spawn() async {
    final workers = await Future.wait([SynthWorker.spawn(), SynthWorker.spawn()]);
    return LoopSynth(workers[0], workers[1]);
  }

  int get computationsLeft => _left.computations;
  int get computationsRight => _right.computations;

  @override
  Future<LoopPair?> request(NoiseSettings settings, int sampleRate) async {
    final gen = ++_generation;
    final seedL = _seeds.nextInt(1 << 32), seedR = _seeds.nextInt(1 << 32);
    final left = _left.request(SynthJob(settings, sampleRate: sampleRate, n: lengthLeft, seed: seedL));
    final right = settings.multi
        ? _right.request(SynthJob(settings, sampleRate: sampleRate, n: lengthRight, seed: seedR))
        : Future<Int16List?>.value(null);
    final l = await left, r = await right;
    if (gen != _generation || l == null || (settings.multi && r == null)) return null;
    return LoopPair(gen, settings, l, r);
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
  }
}
