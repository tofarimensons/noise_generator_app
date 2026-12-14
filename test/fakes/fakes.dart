import 'dart:async';
import 'dart:typed_data';

import 'package:pshhhhh/noise/engine_channel.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:pshhhhh/noise/synth_worker.dart';

class FakeEngine implements NoiseEngineApi {
  final _playing = StreamController<bool>.broadcast();
  bool isOn = false;
  bool refusePlay = false;
  final loops = <(Int16List, Int16List?, String)>[];
  final titles = <String>[];

  /// Simulates a change from outside the app (notification, call…).
  void external(bool on) {
    isOn = on;
    _playing.add(on);
  }

  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Future<bool> isPlaying() async => isOn;
  @override
  Future<bool> hasLoop() async => loops.isNotEmpty;
  @override
  Future<int> sampleRate() async => 48000;
  @override
  Future<void> setLoop(Int16List left, Int16List? right, String title) async => loops.add((left, right, title));
  @override
  Future<void> setTitle(String title) async => titles.add(title);
  @override
  Future<void> play() async {
    if (refusePlay) return;
    external(true);
  }

  @override
  Future<void> pause() async => external(false);
}

/// Returns tiny loops at once; remembers what it was asked.
class FakeSynth implements LoopSource {
  final requests = <NoiseSettings>[];
  int _gen = 0;

  @override
  Future<LoopPair?> request(NoiseSettings settings, int sampleRate) async {
    requests.add(settings);
    final l = Int16List.fromList(List.generate(64, (i) => (i * 37) % 200 - 100));
    final r = settings.multi ? Int16List.fromList(List.generate(60, (i) => (i * 53) % 200 - 100)) : null;
    return LoopPair(++_gen, settings, l, r);
  }

  @override
  void dispose() {}
}
