import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/presentation/utils/format_number.dart';

void main() {
  test('percentages keep a decimal only while they are small', () {
    expect(formatPercent(0.0231), '2.3%');
    expect(formatPercent(0.0994), '9.9%');
    expect(formatPercent(0.0996), '10%');
    expect(formatPercent(0.451), '45%');
    expect(formatPercent(0), '0.0%');
  });

  test('separates thousands', () {
    expect(formatMegawatts(0), '0');
    expect(formatMegawatts(999.6), '1,000');
    expect(formatMegawatts(1218), '1,218');
    expect(formatMegawatts(1234567), '1,234,567');
  });

  test('writes prices in pounds and pence', () {
    expect(formatPounds(70.35), '£70.35');
    expect(formatPounds(-1.6), '−£1.60');
    expect(formatPounds(-0.004), '£0.00');
  });
}
