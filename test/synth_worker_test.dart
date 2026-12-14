import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/noise/synth.dart';
import 'package:pshhhhh/noise/synth_worker.dart';

void main() {
  final settings = NoiseSettings(algorithm: NoiseAlgorithm.gaussian);

  test('latest request wins', () async {
    final w = await SynthWorker.spawn();
    addTearDown(w.dispose);
    final futures = [
      for (var i = 0; i < 10; i++) w.request(SynthJob(settings, sampleRate: 48000, n: 1 << 14, seed: i)),
    ];
    final results = await Future.wait(futures);
    expect(w.computations, lessThanOrEqualTo(2));
    expect(results.where((r) => r != null).length, lessThanOrEqualTo(2));
    expect(results.last, synthesize(settings, sampleRate: 48000, n: 1 << 14, seed: 9));
  });

  test('Multi gives two independent loops of different lengths', () async {
    final synth = LoopSynth(await SynthWorker.spawn(), await SynthWorker.spawn(), lengthLeft: 1 << 14, lengthRight: 15 << 10);
    addTearDown(synth.dispose);
    final pair = (await synth.request(settings.copyWith(multi: true), 48000))!;
    final l = pair.left, r = pair.right!;
    expect(l.length, 1 << 14);
    expect(r.length, 15 << 10);
    var sxy = 0.0, sxx = 0.0, syy = 0.0;
    for (var i = 0; i < r.length; i++) {
      sxy += l[i] * r[i];
      sxx += l[i] * l[i];
      syy += r[i] * r[i];
    }
    expect((sxy / sqrt(sxx * syy)).abs(), lessThan(0.05));
  });

  test('mono gives one loop; stale requests give null', () async {
    final synth = LoopSynth(await SynthWorker.spawn(), await SynthWorker.spawn(), lengthLeft: 1 << 12, lengthRight: 15 << 8);
    addTearDown(synth.dispose);
    final first = synth.request(settings, 48000);
    final second = synth.request(settings.copyWith(centerHz: 1000), 48000);
    expect(await first, isNull);
    final pair = (await second)!;
    expect(pair.right, isNull);
    expect(pair.settings.centerHz, 1000);
    expect(synth.computationsRight, 0);
  });

  test('the left/right pair repeats only after 5 minutes', () {
    int gcd(int a, int b) => b == 0 ? a : gcd(b, a % b);
    final lcm = loopLengthLeft ~/ gcd(loopLengthLeft, loopLengthRight) * loopLengthRight;
    expect(lcm / 48000, greaterThanOrEqualTo(300));
    expect(lcm / 44100, greaterThanOrEqualTo(300));
    expect(1 - loopLengthRight / loopLengthLeft, inInclusiveRange(0.03, 0.10));
  });
}
