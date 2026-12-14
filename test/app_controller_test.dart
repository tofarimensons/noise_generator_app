import 'package:flutter_test/flutter_test.dart';
import 'package:pshhhhh/app_controller.dart';
import 'package:pshhhhh/noise/algorithm.dart';
import 'package:pshhhhh/noise/noise_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes/fakes.dart';

void main() {
  late FakeEngine engine;
  late FakeSynth synth;
  var asked = 0;

  Future<AppController> make([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    engine = FakeEngine();
    synth = FakeSynth();
    asked = 0;
    final c = AppController(
      engine: engine,
      synth: synth,
      prefs: await SharedPreferences.getInstance(),
      askNotifications: () async => asked++,
    )..load();
    await c.start();
    await pumpEventQueue();
    return c;
  }

  group('playback', () {
    test('start sends the first loop', () async {
      final c = await make();
      expect(engine.loops, hasLength(1));
      expect(engine.loops.single.$2, isNull);
      expect(c.loops.value, isNotNull);
    });

    test('settings changes send loops; Multi sends a pair', () async {
      final c = await make();
      c.setSettings(c.settings.copyWith(multi: true));
      await pumpEventQueue();
      expect(engine.loops.last.$2, isNotNull);
      await Future<void>.delayed(AppController.throttle * 2);
      c.setSettings(c.settings.copyWith(multi: false));
      await Future<void>.delayed(AppController.throttle * 2);
      expect(engine.loops.last.$2, isNull);
    });

    test('drags are throttled with a trailing request', () async {
      final c = await make();
      final before = synth.requests.length;
      for (var i = 0; i < 20; i++) {
        c.setSettings(c.settings.copyWith(centerHz: 100.0 + i));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final sent = synth.requests.length - before;
      // About one per 100 ms over ~200 ms of dragging, plus the trailing one.
      expect(sent, inInclusiveRange(2, 5));
      expect(synth.requests.last.centerHz, 119);
    });

    test('toggle plays and pauses; asks for notifications once', () async {
      final c = await make();
      await c.togglePlay();
      await pumpEventQueue();
      expect(c.playing, isTrue);
      await c.togglePlay();
      await pumpEventQueue();
      expect(c.playing, isFalse);
      await c.togglePlay();
      await pumpEventQueue();
      expect(asked, 1);
    });

    test('engine events update playing', () async {
      final c = await make();
      engine.external(true);
      await pumpEventQueue();
      expect(c.playing, isTrue);
      engine.external(false);
      await pumpEventQueue();
      expect(c.playing, isFalse);
    });

    test('a refused play leaves it paused', () async {
      final c = await make();
      engine.refusePlay = true;
      await c.togglePlay();
      await pumpEventQueue();
      expect(c.playing, isFalse);
    });
  });

  group('saved noises', () {
    test('save as new with a suggested name', () async {
      final c = await make();
      expect(c.suggestName(), 'My noise');
      c.savePreset('My noise');
      expect(c.suggestName(), 'My noise 2');
      expect(c.activePreset, 'My noise');
      expect(c.presets.keys.last, 'My noise');
      expect(c.nameAvailable('My noise'), isFalse);
      expect(c.nameAvailable('  '), isFalse);
    });

    test('apply loads settings and marks active', () async {
      final c = await make();
      c.applyPreset('Brown');
      expect(c.settings, c.presets['Brown']);
      expect(c.activePreset, 'Brown');
      expect(c.presetModified, isFalse);
      expect(c.title, 'Brown');
    });

    test('edit, unsaved state, save again, move back', () async {
      final c = await make();
      c.savePreset('Rain');
      final stored = c.settings;
      c.setSettings(c.settings.withLevel(5, 0.3));
      expect(c.presetModified, isTrue);
      expect(c.title, 'Rain (edited)');
      c.setSettings(stored);
      expect(c.presetModified, isFalse);
      c.setSettings(c.settings.withLevel(5, 0.3));
      c.savePreset('Rain');
      expect(c.presetModified, isFalse);
      expect(c.presets['Rain']!.levels[5], 0.3);
    });

    test('rename keeps place, settings and active', () async {
      final c = await make();
      c.applyPreset('Pink');
      final pink = c.presets['Pink'];
      c.renamePreset('Pink', 'Soft pink');
      expect(c.presets.keys.toList()[1], 'Soft pink');
      expect(c.presets['Soft pink'], pink);
      expect(c.activePreset, 'Soft pink');
      c.renamePreset('Soft pink', 'Brown');
      expect(c.presets.containsKey('Soft pink'), isTrue, reason: 'taken name refused');
    });

    test('delete clears active but keeps the sound', () async {
      final c = await make();
      c.applyPreset('Brown');
      final s = c.settings;
      c.deletePreset('Brown');
      expect(c.presets.containsKey('Brown'), isFalse);
      expect(c.activePreset, isNull);
      expect(c.settings, s);
    });
  });

  group('persistence', () {
    test('first launch has the six colours and no active noise', () async {
      final c = await make();
      expect(c.presets.keys, ['White', 'Pink', 'Brown', 'Blue', 'Violet', 'Grey']);
      expect(c.activePreset, isNull);
    });

    test('restart restores settings, noises, order and active', () async {
      final c = await make();
      c.applyPreset('Pink');
      c.setSettings(c.settings.copyWith(windowOct: 3, multi: true).withLevel(1, 0.3));
      c.savePreset('Night');
      c.deletePreset('Violet');
      await c.save();
      final saved = (await SharedPreferences.getInstance()).getString('state')!;

      final d = await make({'state': saved});
      expect(d.settings, c.settings);
      expect(d.settings.multi, isTrue);
      expect(d.presets.keys, c.presets.keys);
      expect(d.presets['Night'], c.presets['Night']);
      expect(d.activePreset, 'Night');
      expect(d.presets.containsKey('Violet'), isFalse);
    });

    test('palette defaults to oil and survives a restart', () async {
      final c = await make();
      expect(c.palette, 'oil');
      var notified = 0;
      c.addListener(() => notified++);
      c.setPalette('ember');
      expect(notified, 1);
      await c.save();
      final saved = (await SharedPreferences.getInstance()).getString('state')!;
      expect((await make({'state': saved})).palette, 'ember');
    });
  });

  test('NoiseAlgorithm default is True random', () async {
    final c = await make();
    expect(c.settings.algorithm, NoiseAlgorithm.random);
    expect(c.settings, NoiseSettings());
  });
}
