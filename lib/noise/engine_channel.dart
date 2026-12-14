import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// The native audio player. Playback state is owned by the native side (it
/// also changes from the notification, calls and unplugged headphones); Dart
/// mirrors it through [playing].
abstract class NoiseEngineApi {
  /// Playing / paused, whenever it changes (also right after listening).
  Stream<bool> get playing;

  Future<bool> isPlaying();
  Future<bool> hasLoop();
  Future<int> sampleRate();

  /// Replaces the loop; [right] is null in mono. Crossfades while playing.
  Future<void> setLoop(Int16List left, Int16List? right, String title);

  /// Name shown in the notification.
  Future<void> setTitle(String title);
  Future<void> play();
  Future<void> pause();
}

class MethodChannelEngine implements NoiseEngineApi {
  static const _methods = MethodChannel('pshhhhh/engine');
  static const _events = EventChannel('pshhhhh/events');

  late final Stream<bool> _playing =
      _events.receiveBroadcastStream().map((e) => (e as Map)['playing'] == true).asBroadcastStream();

  @override
  Stream<bool> get playing => _playing;

  Future<Map<Object?, Object?>> _state() async => (await _methods.invokeMethod<Map<Object?, Object?>>('state'))!;

  @override
  Future<bool> isPlaying() async => (await _state())['playing'] == true;

  @override
  Future<bool> hasLoop() async => (await _state())['hasLoop'] == true;

  @override
  Future<int> sampleRate() async => (await _methods.invokeMethod<int>('sampleRate'))!;

  /// Int16List isn't a standard channel type; send the raw little-endian bytes.
  static Uint8List _bytes(Int16List x) => x.buffer.asUint8List(x.offsetInBytes, x.lengthInBytes);

  @override
  Future<void> setLoop(Int16List left, Int16List? right, String title) => _methods.invokeMethod('setLoop', {
        'left': _bytes(left),
        'right': right == null ? null : _bytes(right),
        'title': title,
      });

  @override
  Future<void> setTitle(String title) => _methods.invokeMethod('setTitle', {'title': title});

  @override
  Future<void> play() => _methods.invokeMethod('play');

  @override
  Future<void> pause() => _methods.invokeMethod('pause');
}
