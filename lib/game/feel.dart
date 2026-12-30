/// Sound and touch feedback. The game calls [feel]; what, if anything,
/// comes out depends on the player's settings and on the backend, which is
/// silent until the app installs a real one (tests never do).
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'access.dart';

/// Something that can make a noise and nudge the phone.
abstract class FeelBackend {
  void play(String name, double volume);

  /// [strength] 0 is a tick, 1 a tap, 2 a thump.
  void buzz(int strength);
}

class Feel extends ChangeNotifier {
  FeelBackend? backend;

  /// Called with the new settings whenever the player changes one.
  void Function(bool sound, bool haptics)? onChange;

  bool _sound = true, _haptics = true;
  bool get sound => _sound;
  bool get haptics => _haptics;

  void restore({required bool sound, required bool haptics}) {
    _sound = sound;
    _haptics = haptics;
  }

  set sound(bool on) {
    _sound = on;
    onChange?.call(_sound, _haptics);
    notifyListeners();
    play('tap');
  }

  set haptics(bool on) {
    _haptics = on;
    onChange?.call(_sound, _haptics);
    notifyListeners();
    buzz(1);
  }

  /// Plays assets/audio/[name].wav, [after] seconds from now.
  void play(String name, {double volume = 1, double after = 0}) {
    final b = backend;
    if (b == null || !_sound) return;
    if (after <= 0) {
      b.play(name, volume);
    } else {
      Timer(Duration(milliseconds: (after * 1000 / access.pace).round()), () {
        if (_sound) b.play(name, volume);
      });
    }
  }

  void buzz(int strength, {double after = 0}) {
    final b = backend;
    if (b == null || !_haptics) return;
    if (after <= 0) {
      b.buzz(strength);
    } else {
      Timer(Duration(milliseconds: (after * 1000 / access.pace).round()), () {
        if (_haptics) b.buzz(strength);
      });
    }
  }
}

final feel = Feel();

/// Every sound shipped in assets/audio.
final soundNames = [
  for (var i = 0; i < noteCount; i++) 'note$i',
  'store', 'pickup', 'capture', 'extra', 'tally', 'cast', 'hit', 'sweep',
  'refill', 'thunder', 'spell', 'win', 'lose', 'tap', 'coin', 'boon', //
];

/// The sowing scale has this many steps: note0 … note9.
const noteCount = 10;

/// Plays through the device: one low-latency player per sound, so a sound
/// can be retriggered at once and different sounds overlap.
class DeviceFeel implements FeelBackend {
  final _players = <String, AudioPlayer>{};

  /// Mixes with whatever the player is already listening to, and loads the
  /// short sounds up front so the first stone is not late.
  Future<void> warmUp() async {
    try {
      await AudioPlayer.global.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build());
      for (final n in soundNames) {
        await _player(n).setSource(AssetSource('audio/$n.wav'));
      }
      debugPrint('feel: ${soundNames.length} sounds ready');
    } catch (e) {
      // No audio device, or a platform without one: stay quiet.
      debugPrint('feel: warm-up failed: $e');
    }
  }

  AudioPlayer _player(String name) => _players.putIfAbsent(
      name,
      () => AudioPlayer(playerId: name)
        ..setPlayerMode(PlayerMode.lowLatency)
        ..setReleaseMode(ReleaseMode.stop));

  @override
  void play(String name, double volume) {
    final p = _player(name);
    () async {
      try {
        await p.stop();
        await p.play(AssetSource('audio/$name.wav'), volume: volume);
      } catch (e) {
        debugPrint('feel: $name failed: $e');
      }
    }();
  }

  @override
  void buzz(int strength) {
    switch (strength) {
      case 0:
        HapticFeedback.selectionClick();
      case 1:
        HapticFeedback.lightImpact();
      default:
        HapticFeedback.mediumImpact();
    }
  }
}
