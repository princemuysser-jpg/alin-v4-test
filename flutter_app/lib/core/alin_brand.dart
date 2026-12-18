/// Brand images for the store app.
///
/// From 10 December to 15 January the New Year version of the logo
/// (Santa hat, stars and 2027) is shown, then the normal logo comes back
/// on its own without a new release.
bool alinNewYearSeason(DateTime now) =>
    (now.month == 12 && now.day >= 10) || (now.month == 1 && now.day <= 15);

class AlinBrand {
  const AlinBrand._();

  static String logoFor(DateTime now) => alinNewYearSeason(now)
      ? 'assets/images/alin_logo_ny.png'
      : 'assets/images/alin_logo.png';

  static String iconFor(DateTime now) => alinNewYearSeason(now)
      ? 'assets/images/alin_icon_ny.png'
      : 'assets/images/alin_icon.png';

  static String get logo => logoFor(DateTime.now());
  static String get icon => iconFor(DateTime.now());
}
