import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'noise/colour_presets.dart';
import 'noise/engine_channel.dart';
import 'noise/noise_settings.dart';
import 'noise/synth_worker.dart';

/// Asks for the notification permission (Android 13+). The answer doesn't
/// matter: noise plays either way.
Future<void> askNotificationPermission() async {
  try {
    await Permission.notification.request();
  } catch (e) {
    debugPrint('notification permission: $e');
  }
}

/// App state: current sound settings, saved noises, and playback, which is
/// owned by the native engine and mirrored here.
class AppController extends ChangeNotifier {
  final NoiseEngineApi engine;
  final LoopSource synth;
  final SharedPreferences _prefs;
  final Future<void> Function() _askNotifications;

  static const _stateKey = 'state';
  static const _askedKey = 'askedNotifications';
  static const throttle = Duration(milliseconds: 100);
  static const _saveDelay = Duration(milliseconds: 500);

  AppController({
    required this.engine,
    required this.synth,
    required this._prefs,
    this._askNotifications = askNotificationPermission,
  });

  NoiseSettings settings = NoiseSettings();

  /// Saved noises in the order they were created.
  Map<String, NoiseSettings> presets = {};

  /// Saved noise applied or saved last; [settings] may have changed since.
  String? activePreset;

  /// Id of the visualiser's colour palette; the UI maps it to colours.
  String palette = 'oil';

  bool playing = false;
  int sampleRate = 48000;

  /// The loops playing now, for the visualiser.
  final loops = ValueNotifier<LoopPair?>(null);

  StreamSubscription<bool>? _playingSub;
  Timer? _throttleTimer;
  bool _requestPending = false;
  Timer? _saveTimer;
  final _firstLoop = Completer<void>();
  bool _disposed = false;

  /// Reads saved state. On first launch, starts with the colour noises.
  void load() {
    final saved = _prefs.getString(_stateKey);
    if (saved == null) {
      presets = colourPresets();
      return;
    }
    try {
      final j = jsonDecode(saved) as Map<String, dynamic>;
      settings = NoiseSettings.fromJson(j['settings'] as Map<String, dynamic>);
      presets = {
        for (final p in (j['presets'] as List).cast<Map<String, dynamic>>())
          p['name'] as String: NoiseSettings.fromJson(p['settings'] as Map<String, dynamic>),
      };
      final active = j['active'] as String?;
      activePreset = presets.containsKey(active) ? active : null;
      palette = j['palette'] as String? ?? palette;
    } catch (e) {
      debugPrint('saved state ignored: $e');
      presets = colourPresets();
    }
  }

  /// Connects to the engine and computes the first loop.
  Future<void> start() async {
    _playingSub = engine.playing.listen((p) {
      if (p == playing) return;
      playing = p;
      notifyListeners();
    });
    try {
      sampleRate = await engine.sampleRate();
      playing = await engine.isPlaying();
    } catch (e) {
      debugPrint('engine unavailable: $e');
    }
    _requestLoop();
  }

  // --- Playback ---------------------------------------------------------------

  String get title {
    final a = activePreset;
    if (a == null) return 'Custom';
    return presetModified ? '$a (edited)' : a;
  }

  Future<void> togglePlay() async {
    // The engine reports the real state back on [NoiseEngineApi.playing]
    // (it may refuse to play, e.g. during a call).
    if (playing) {
      await engine.pause();
      return;
    }
    if (_prefs.getBool(_askedKey) != true) {
      await _prefs.setBool(_askedKey, true);
      await _askNotifications();
    }
    await _firstLoop.future;
    await engine.play();
  }

  // --- Settings -----------------------------------------------------------------

  void setSettings(NoiseSettings s) {
    if (s == settings) return;
    final oldTitle = title;
    settings = s;
    _changed(oldTitle);
    _scheduleLoop();
  }

  /// Sends at most one synth request per [throttle], plus a trailing one.
  void _scheduleLoop() {
    if (_throttleTimer != null) {
      _requestPending = true;
      return;
    }
    _requestLoop();
    _throttleTimer = Timer(throttle, _onThrottle);
  }

  void _onThrottle() {
    _throttleTimer = null;
    if (_requestPending) {
      _requestPending = false;
      _scheduleLoop();
    }
  }

  Future<void> _requestLoop() async {
    final pair = await synth.request(settings, sampleRate);
    if (pair == null || _disposed) return;
    loops.value = pair;
    try {
      await engine.setLoop(pair.left, pair.right, title);
    } catch (e) {
      debugPrint('setLoop failed: $e');
    }
    if (!_firstLoop.isCompleted) _firstLoop.complete();
  }

  void setPalette(String id) {
    if (id == palette) return;
    palette = id;
    _changed(title);
  }

  // --- Saved noises -------------------------------------------------------------

  /// Whether [settings] differ from the active saved noise.
  bool get presetModified => activePreset != null && presets[activePreset] != settings;

  /// An unused name: "My noise", "My noise 2", …
  String suggestName([String base = 'My noise']) {
    var name = base;
    for (var i = 2; presets.containsKey(name); i++) {
      name = '$base $i';
    }
    return name;
  }

  void applyPreset(String name) {
    final s = presets[name];
    if (s == null) return;
    final oldTitle = title;
    activePreset = name;
    if (s != settings) {
      settings = s;
      _scheduleLoop();
    }
    _changed(oldTitle);
  }

  /// Stores the current settings as [name], replacing a noise of that name.
  void savePreset(String name) {
    final oldTitle = title;
    presets = {...presets, name: settings};
    activePreset = name;
    _changed(oldTitle);
  }

  /// Whether [name] can be used for a new noise.
  bool nameAvailable(String name) => name.trim().isNotEmpty && !presets.containsKey(name.trim());

  void renamePreset(String from, String to) {
    if (from == to || !presets.containsKey(from) || presets.containsKey(to)) return;
    final oldTitle = title;
    presets = {for (final e in presets.entries) e.key == from ? to : e.key: e.value};
    if (activePreset == from) activePreset = to;
    _changed(oldTitle);
  }

  void deletePreset(String name) {
    final oldTitle = title;
    presets = {...presets}..remove(name);
    if (activePreset == name) activePreset = null;
    _changed(oldTitle);
  }

  /// Adds noises (already renamed to free names) at the end of the list.
  void addPresets(Map<String, NoiseSettings> noises) {
    if (noises.isEmpty) return;
    presets = {...presets, ...noises};
    _changed(title);
  }

  // --- Persistence ----------------------------------------------------------------

  void _changed(String oldTitle) {
    notifyListeners();
    _scheduleSave();
    final t = title;
    if (t != oldTitle) engine.setTitle(t).catchError((Object e) => debugPrint('setTitle: $e'));
  }

  Map<String, Object?> toJson() => {
        'settings': settings.toJson(),
        'presets': [
          for (final e in presets.entries) {'name': e.key, 'settings': e.value.toJson()},
        ],
        'active': activePreset,
        'palette': palette,
      };

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, save);
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    await _prefs.setString(_stateKey, jsonEncode(toJson()));
  }

  @override
  void dispose() {
    _disposed = true;
    if (_saveTimer != null) save();
    _throttleTimer?.cancel();
    _playingSub?.cancel();
    loops.dispose();
    synth.dispose();
    super.dispose();
  }
}
