import 'package:flutter/material.dart';

/// Shows the New Year version of the brand from 10 December to 15 January,
/// then goes back to the normal logo on its own.
bool businessNewYearSeason(DateTime now) =>
    (now.month == 12 && now.day >= 10) || (now.month == 1 && now.day <= 15);

String _asset(String name, DateTime? now) {
  final festive = businessNewYearSeason(now ?? DateTime.now());
  return 'assets/brand/alin_$name${festive ? '_ny' : ''}.png';
}

/// Small square ALIN Business mark (chart + pen) used in headers and menus.
class BusinessAppMark extends StatelessWidget {
  final double size;
  final DateTime? now;
  const BusinessAppMark({super.key, this.size = 64, this.now});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Image.asset(
      _asset('mark', now),
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'شعار لوحة تحكم آلين',
    ),
  );
}

/// Full ALIN dashboard logo with the wordmark.
/// [wide] shows the horizontal version, otherwise the square one.
class BusinessBrandLogo extends StatelessWidget {
  final double width;
  final bool wide;
  final DateTime? now;
  const BusinessBrandLogo({
    super.key,
    required this.width,
    this.wide = false,
    this.now,
  });

  @override
  Widget build(BuildContext context) => Image.asset(
    _asset(wide ? 'wide' : 'square', now),
    width: width,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.medium,
    semanticLabel: 'آلين — لوحة التحكم',
  );
}
