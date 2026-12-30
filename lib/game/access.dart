/// The player's accessibility options. The screens and the board read
/// [access]; the app saves it whenever it changes and restores it at start.
library;

import 'package:flutter/foundation.dart';

class Access extends ChangeNotifier {
  /// Called with the options to save whenever the player changes one.
  void Function(Map<String, Object?> saved)? onChange;

  /// The most the game's text is ever enlarged. Past this the board and its
  /// counts no longer fit a phone held sideways.
  static const maxText = 1.3;

  static const paces = [0.6, 1.0, 1.6];
  static const paceNames = ['slow', 'normal', 'fast'];

  bool _largeText = false, _plainFont = false, _confirmMoves = false;
  int _speed = 1;
  bool? _reduceMotion;

  /// What the device asks for. The app keeps these up to date.
  double systemText = 1;
  bool systemStill = false;

  bool get largeText => _largeText;
  bool get plainFont => _plainFont;
  bool get confirmMoves => _confirmMoves;

  /// 0 slow, 1 normal, 2 fast.
  int get speed => _speed;

  /// Null follows the device.
  bool? get reduceMotion => _reduceMotion;

  set largeText(bool v) => _set(() => _largeText = v);
  set plainFont(bool v) => _set(() => _plainFont = v);
  set confirmMoves(bool v) => _set(() => _confirmMoves = v);
  set speed(int v) => _set(() => _speed = v.clamp(0, paces.length - 1));
  set reduceMotion(bool? v) => _set(() => _reduceMotion = v);

  /// How much faster than normal a duel plays.
  double get pace => paces[_speed];

  /// Whether shaking and flickering are left out.
  bool get still => _reduceMotion ?? systemStill;

  /// How much all text is enlarged.
  double get textFactor =>
      _largeText ? maxText : systemText.clamp(1.0, maxText).toDouble();

  void _set(void Function() change) {
    change();
    onChange?.call(toJson());
    notifyListeners();
  }

  Map<String, Object?> toJson() => {
        'largeText': _largeText,
        'plainFont': _plainFont,
        'confirmMoves': _confirmMoves,
        'speed': _speed,
        'reduceMotion': _reduceMotion,
      };

  /// Takes saved options without telling anyone. Anything missing or of
  /// the wrong kind keeps its default.
  void restore(Map<String, Object?>? j) {
    _largeText = j?['largeText'] == true;
    _plainFont = j?['plainFont'] == true;
    _confirmMoves = j?['confirmMoves'] == true;
    final s = j?['speed'];
    _speed = s is int ? s.clamp(0, paces.length - 1) : 1;
    final r = j?['reduceMotion'];
    _reduceMotion = r is bool ? r : null;
  }

  /// Back to the defaults, for tests.
  void reset() {
    restore(null);
    systemText = 1;
    systemStill = false;
    onChange = null;
  }
}

final access = Access();
