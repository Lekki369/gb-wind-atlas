/// Gigawatts to one decimal place, for example "16.9".
String formatGigawatts(num megawatts) => (megawatts / 1000).toStringAsFixed(1);

/// Whole megawatts with thousands separators, for example "1,218".
String formatMegawatts(num megawatts) => megawatts
    .round()
    .toString()
    .replaceAllMapped(RegExp(r'(?<=\d)(?=(\d{3})+$)'), (_) => ',');

/// A part of a whole, from 0 to 1, for example "2.3%" or "45%".
String formatPercent(double part) {
  final percent = part * 100;
  // Rounds first, so that 9.96% is written as 10% and not as 10.0%.
  final small = double.parse(percent.toStringAsFixed(1)) < 10;
  return '${percent.toStringAsFixed(small ? 1 : 0)}%';
}

/// Pounds and pence with a true minus sign, for example "£70.35" or "−£1.60".
String formatPounds(double value) {
  final text = value.abs().toStringAsFixed(2);
  return value < 0 && double.parse(text) != 0 ? '−£$text' : '£$text';
}

/// A signed value with a true minus sign, for example "+3.6" or "−1.2".
String formatSigned(double value, {int decimals = 1}) {
  final text = value.abs().toStringAsFixed(decimals);
  if (double.parse(text) == 0) return text;
  return value < 0 ? '−$text' : '+$text';
}

/// Metres per second and miles per hour, for example "14.2 m/s (32 mph)".
String formatWindSpeed(double metresPerSecond) =>
    '${metresPerSecond.toStringAsFixed(1)} m/s '
    '(${formatMilesPerHour(metresPerSecond)})';

/// For example "32 mph" for 14.2.
String formatMilesPerHour(double metresPerSecond) =>
    '${(metresPerSecond * 3600 / 1609.344).round()} mph';
