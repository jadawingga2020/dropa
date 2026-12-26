import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/brew_status.dart';

/// Deterministic, clearly-labelled simulation used ONLY by Demo Mode while the
/// real BLE scale transport is not implemented yet.
///
/// Real Scale Mode never reads from this controller. The screen keeps its own
/// real-mode state empty (`--.- g`, idle) so no simulated reading can leak into
/// Real mode.
class DemoBrewController extends ChangeNotifier {
  DemoBrewController({bool autoStart = false}) {
    if (autoStart) {
      primaryAction();
    }
  }

  static const Duration tickInterval = Duration(milliseconds: 50);

  static const double minFlow = 0.0;
  static const double maxFlow = 8.0;
  static const double defaultFlow = 3.5;

  static const double minTarget = 100.0;
  static const double maxTarget = 500.0;
  static const double defaultTarget = 250.0;

  BrewStatus _status = BrewStatus.ready;
  double _extractedGrams = 0;
  Duration _elapsed = Duration.zero;
  double _flowGramsPerSecond = defaultFlow;
  double _targetGrams = defaultTarget;
  Timer? _timer;

  BrewStatus get status => _status;
  double get extractedGrams => _extractedGrams;
  Duration get elapsed => _elapsed;
  double get flowGramsPerSecond => _flowGramsPerSecond;
  double get targetGrams => _targetGrams;

  bool get isBrewing => _status == BrewStatus.brewing;

  bool get canReset =>
      _status != BrewStatus.ready ||
      _extractedGrams > 0 ||
      _elapsed != Duration.zero;

  /// Primary button intent: Start/Resume while not brewing, Pause while
  /// brewing, and Start again (from zero) after completion.
  void primaryAction() {
    switch (_status) {
      case BrewStatus.brewing:
        pause();
        break;
      case BrewStatus.ready:
      case BrewStatus.paused:
      case BrewStatus.idle:
        _begin();
        break;
      case BrewStatus.completed:
        _extractedGrams = 0;
        _elapsed = Duration.zero;
        _begin();
        break;
    }
  }

  void pause() {
    if (_status != BrewStatus.brewing) {
      return;
    }
    _stopTimer();
    _status = BrewStatus.paused;
    notifyListeners();
  }

  void reset() {
    _stopTimer();
    _status = BrewStatus.ready;
    _extractedGrams = 0;
    _elapsed = Duration.zero;
    notifyListeners();
  }

  void setFlow(double value) {
    final double clamped = value.clamp(minFlow, maxFlow);
    if (clamped == _flowGramsPerSecond) {
      return;
    }
    _flowGramsPerSecond = clamped;
    notifyListeners();
  }

  void setTarget(double value) {
    final double clamped = value.clamp(minTarget, maxTarget);
    if (clamped == _targetGrams) {
      return;
    }
    _targetGrams = clamped;
    if ((_status == BrewStatus.brewing || _status == BrewStatus.paused) &&
        _extractedGrams >= _targetGrams) {
      _complete();
    }
    notifyListeners();
  }

  void _begin() {
    _status = BrewStatus.brewing;
    _stopTimer();
    _timer = Timer.periodic(tickInterval, _handleTick);
    notifyListeners();
  }

  void _handleTick(Timer timer) {
    if (_status != BrewStatus.brewing) {
      return;
    }
    _elapsed += tickInterval;
    final double dtSeconds = tickInterval.inMilliseconds / 1000.0;
    final double next = _extractedGrams + _flowGramsPerSecond * dtSeconds;
    if (_flowGramsPerSecond > 0 && next >= _targetGrams) {
      _complete();
    } else {
      _extractedGrams = next;
    }
    notifyListeners();
  }

  void _complete() {
    _extractedGrams = _targetGrams;
    _status = BrewStatus.completed;
    _stopTimer();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }
}
