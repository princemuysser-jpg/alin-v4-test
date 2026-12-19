import 'dart:async';

/// A location answer from any source, with its accuracy radius in metres.
abstract class LocationFix {
  double get latitude;
  double get longitude;
  double get accuracy;
}

/// Good enough to stop waiting: the courier lands on the right door.
const double preciseLocationMeters = 50;

/// Above this the pin may be on another street, so a landmark is required.
const double roughLocationMeters = 150;

bool isRoughLocation(double accuracy) => accuracy <= 0 || accuracy > roughLocationMeters;

String locationAccuracyText(double accuracy) {
  if (accuracy <= 0) return 'دقة غير معروفة';
  if (accuracy >= 1000) {
    final km = (accuracy / 100).round() / 10;
    return 'دقته ±${km == km.roundToDouble() ? km.round() : km} كم';
  }
  return 'دقته ±${accuracy.round()} م';
}

bool _better(LocationFix candidate, LocationFix? current) {
  if (current == null) return true;
  final a = candidate.accuracy <= 0 ? double.infinity : candidate.accuracy;
  final b = current.accuracy <= 0 ? double.infinity : current.accuracy;
  return a < b;
}

/// Waits for all [sources] and keeps the most accurate answer.
/// Finishes at once when one is within [preciseLocationMeters]. After [window]
/// it returns the best answer so far; if none has arrived yet it keeps waiting
/// for the first one until [hardLimit].
Future<T?> pickBestLocation<T extends LocationFix>(
  List<Future<T?>> sources, {
  Duration window = const Duration(seconds: 12),
  Duration hardLimit = const Duration(seconds: 25),
}) {
  final done = Completer<T?>();
  T? best;
  var finished = 0;
  var windowOver = false;

  void finish() {
    if (!done.isCompleted) done.complete(best);
  }

  for (final source in sources) {
    source.then((value) {
      if (value != null && _better(value, best)) best = value;
      if (best != null && best!.accuracy > 0 && best!.accuracy <= preciseLocationMeters) finish();
      if (windowOver && best != null) finish();
    }, onError: (_) {}).whenComplete(() {
      finished++;
      if (finished >= sources.length) finish();
    });
  }

  Timer(window, () {
    windowOver = true;
    if (best != null) finish();
  });
  Timer(hardLimit, finish);
  if (sources.isEmpty) finish();
  return done.future;
}
