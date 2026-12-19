import 'dart:async';

import 'package:alin_flutter/core/location_pick.dart';
import 'package:flutter_test/flutter_test.dart';

class _Fix implements LocationFix {
  @override
  final double latitude = 33.3;
  @override
  final double longitude = 44.4;
  @override
  final double accuracy;
  _Fix(this.accuracy);
}

Future<_Fix?> _after(int ms, double? accuracy) =>
    Future.delayed(Duration(milliseconds: ms), () => accuracy == null ? null : _Fix(accuracy));

void main() {
  test('a rough first answer does not win over a precise later one', () async {
    final best = await pickBestLocation<_Fix>([_after(10, 1800), _after(60, 20)],
        window: const Duration(seconds: 2));
    expect(best!.accuracy, 20);
  });

  test('stops early once a precise answer arrives', () async {
    final watch = Stopwatch()..start();
    final best = await pickBestLocation<_Fix>([_after(20, 30), _after(3000, 5)],
        window: const Duration(seconds: 2));
    expect(best!.accuracy, 30);
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });

  test('after the window, the best answer so far is used', () async {
    final best = await pickBestLocation<_Fix>([_after(10, 900), _after(20, 400), _after(5000, 10)],
        window: const Duration(milliseconds: 200), hardLimit: const Duration(seconds: 3));
    expect(best!.accuracy, 400);
  });

  test('waits past the window for a first answer, null when nothing comes', () async {
    expect((await pickBestLocation<_Fix>([_after(300, 700)],
            window: const Duration(milliseconds: 100), hardLimit: const Duration(seconds: 2)))!
        .accuracy, 700);
    expect(await pickBestLocation<_Fix>([_after(10, null), Future.error('x')],
        window: const Duration(milliseconds: 100)), isNull);
  });

  test('rough and accuracy text', () {
    expect(isRoughLocation(40), isFalse);
    expect(isRoughLocation(600), isTrue);
    expect(isRoughLocation(0), isTrue);
    expect(locationAccuracyText(35.4), 'دقته ±35 م');
    expect(locationAccuracyText(1500), 'دقته ±1.5 كم');
    expect(locationAccuracyText(2000), 'دقته ±2 كم');
  });
}
