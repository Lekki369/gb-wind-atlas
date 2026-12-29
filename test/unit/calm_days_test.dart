import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/calm_record.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/weather_type.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/wind_day.dart';
import 'package:gb_wind_atlas/features/calm_days/infrastructure/calm_days_repository.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/widgets/calendar_layout.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/calm_samples.dart';
import '../support/weather_samples.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CalmYear year(List<num?> shares, {Fleet fleet = Fleet.then}) => CalmYear(
    year: 2026,
    fleet: fleet,
    days: [
      for (final (index, share) in shares.indexed)
        sampleDay(DateTime.utc(2026, 1, 1 + index), share: share, today: share),
    ],
  );

  group('a day', () {
    test('is calm when wind makes less than 12% of supply', () {
      final date = DateTime.utc(2026, 11, 8);
      WindLevel? level(num share) =>
          sampleDay(date, share: share).level(Fleet.then);
      expect(level(0), WindLevel.calm);
      expect(level(11.9), WindLevel.calm);
      expect(level(12), WindLevel.low);
      expect(level(29.9), WindLevel.low);
      expect(level(30), WindLevel.medium);
      expect(level(49.9), WindLevel.medium);
      expect(level(50), WindLevel.high);
    });

    test('is dark when solar makes less than 8%', () {
      final date = DateTime.utc(2026, 11, 8);
      expect(sampleDay(date, share: 5, solar: 7.9).isDark, isTrue);
      expect(sampleDay(date, share: 5, solar: 8).isDark, isFalse);
    });

    test('with today’s wind farms, is compared with what Britain uses now', () {
      final then = sampleDay(DateTime.utc(2010, 12, 7), share: 2, today: 20);
      expect(then.share(Fleet.then), closeTo(0.02, 1e-9));
      expect(then.share(Fleet.today), closeTo(0.2, 1e-9));
      expect(then.level(Fleet.today), WindLevel.low);
    });

    test('has no share while a part is missing', () {
      final gap = sampleDay(
        DateTime.utc(2026, 12, 28),
        share: null,
        today: null,
      );
      expect(gap.share(Fleet.then), isNull);
      expect(gap.level(Fleet.today), isNull);
      expect(gap.isCalm(Fleet.then), isFalse);
      expect(gap.isDark, isFalse);
    });
  });

  group('a year', () {
    test('finds its calm days, the calmest one and the longest spell', () {
      final result = year([5, 40, 8, 3, 9, 60, 11, 11]);
      expect(result.calmDays.map((day) => day.date.day), [1, 3, 4, 5, 7, 8]);
      expect(result.calmest!.date.day, 4);
      expect(result.longestSpell, (from: DateTime.utc(2026, 1, 3), days: 3));
    });

    test('a missing day ends a spell and is not counted', () {
      final result = year([5, 5, null, 5]);
      expect(result.calmDays, hasLength(3));
      expect(result.longestSpell!.days, 2);
    });

    test('can have no calm day', () {
      final result = year([40, 50]);
      expect(result.calmDays, isEmpty);
      expect(result.longestSpell, isNull);
      expect(result.calmest!.date.day, 1);
    });
  });

  group('the calendar', () {
    for (final (width, monthsAcross) in const [(256.0, true), (900.0, false)]) {
      test('has a place for every day at a width of $width', () {
        final layout = CalendarLayout(year: 2024, width: width);
        expect(layout.monthsAcross, monthsAcross);
        expect(layout.size.width, width);
        for (var n = 0; n < 366; n++) {
          final date = DateTime.utc(2024, 1, 1 + n);
          final area = layout.rectOf(date);
          expect(layout.dateAt(area.center), date);
          expect((Offset.zero & layout.size).contains(area.topLeft), isTrue);
          expect(area.right, lessThanOrEqualTo(width + 0.001));
        }
        // Where the 30th of February and the 31st of April would be.
        final next = monthsAcross
            ? Offset(0, layout.cell.height)
            : Offset(layout.cell.width, 0);
        for (final (month, day) in const [(2, 29), (4, 30)]) {
          final last = layout.rectOf(DateTime.utc(2024, month, day)).center;
          expect(layout.dateAt(last + next), isNull);
        }
        expect(layout.dateAt(const Offset(2, 2)), isNull);
      });
    }
  });

  group('the weather', () {
    test('is named in plain words', () {
      const names = {
        'A': 'High pressure over Britain',
        'C': 'Low pressure over Britain',
        'U': 'Light winds from no clear direction',
        'SW': 'South-westerly winds',
        'AN': 'High pressure and northerly winds',
        'CNW': 'Low pressure and north-westerly winds',
      };
      for (final MapEntry(key: code, value: name) in names.entries) {
        expect(WeatherType.parse(code).name, name);
      }
    });

    test('must have a known name', () {
      for (final code in ['', 'X', 'AX', 'NNW']) {
        expect(() => WeatherType.parse(code), throwsFormatException);
      }
    });
  });

  group('the record', () {
    final file = File('assets/calm_days.json').readAsStringSync();

    CalmDaysRepository repository([
      Future<http.Response> Function(http.Request)? handler,
    ]) {
      final json = JsonClient(
        MockClient(handler ?? (_) async => fail('Nothing should be requested')),
      );
      return CalmDaysRepository(
        bundled: BundledFiles(rootBundle.loadString),
        published: PublishedFiles(
          json,
          handler == null ? null : Uri.parse('https://example.com/data/'),
        ),
        weather: OpenMeteoService(json),
      );
    }

    test('has every day since 2009, in order', () async {
      final record = await repository().record();
      expect(record.days.first.date, DateTime.utc(2009));
      for (final (index, day) in record.days.indexed) {
        expect(day.date, DateTime.utc(2009, 1, 1 + index));
        expect(day.share(Fleet.then), inInclusiveRange(0, 1));
        expect(day.share(Fleet.today), inInclusiveRange(0, 1));
        expect(day.weather, isNotNull);
        expect(day.windSpeed, inInclusiveRange(1, 30));
      }
      expect(record.years.first, 2009);
      expect(record.on(DateTime.utc(2026, 11, 8))!.wind, 770);
      expect(record.on(DateTime.utc(2008, 12, 31)), isNull);
    });

    // From a separate calculation with NESO's half hours, in Python.
    test('has the calm days that a calculation by hand found', () async {
      final record = await repository().record();
      const expected = {
        2009: (365, 365),
        2015: (227, 227),
        2017: (142, 129),
        2021: (111, 84),
        2024: (45, 23),
        2025: (40, 20),
      };
      for (final MapEntry(key: year, value: (calm, dark)) in expected.entries) {
        final result = record.year(year, Fleet.then);
        expect(result.calmDays, hasLength(calm), reason: '$year');
        expect(result.dark, dark, reason: '$year');
      }
      final spell = record.year(2018, Fleet.then).longestSpell!;
      expect(spell, (from: DateTime.utc(2018, 7, 3), days: 25));
    });

    test('today’s wind farms would have had calm days every year', () async {
      final record = await repository().record();
      final calm = {
        for (final year in record.years.where((year) => year < 2026))
          year: record.year(year, Fleet.today).calmDays.length,
      };
      expect(calm.values, everyElement(inInclusiveRange(20, 80)));
      expect(calm[2021], 68);
      expect(calm[2010], 44);
    });

    test('high pressure is behind most calm days', () async {
      final (:calm, :all) = (await repository().record()).highPressure;
      expect(calm, inInclusiveRange(0.6, 0.75));
      expect(all, inInclusiveRange(0.3, 0.4));
    });

    test('opens on last year until March', () {
      int mainYear(DateTime last) => sampleRecord(last, const []).mainYear;
      expect(mainYear(DateTime.utc(2026, 2, 28)), 2025);
      expect(mainYear(DateTime.utc(2026, 3)), 2026);
    });

    test(
      'comes from the site first, and from the app if that breaks',
      () async {
        final shorter = jsonDecode(file) as Map<String, Object?>;
        shorter['days'] = {
          for (final MapEntry(:key, :value)
              in (shorter['days']! as Map<String, Object?>).entries)
            key: switch (value) {
              final String types => types.split(' ').take(400).join(' '),
              final List<Object?> numbers => numbers.take(400).toList(),
              _ => null,
            },
        };
        final whole = (await repository().record()).days.length;
        final published = await repository(
          (_) async => http.Response(jsonEncode(shorter), 200),
        ).record();
        expect(published.days, hasLength(400));
        for (final response in [
          http.Response('', 404),
          http.Response('not json', 200),
          http.Response('{"first":"2009-01-01"}', 200),
          http.Response(file.replaceFirst('"A ', '"'), 200),
        ]) {
          final record = await repository((_) async => response).record();
          expect(record.days, hasLength(whole));
        }
      },
    );

    test('a day without weather yet keeps its power', () async {
      final late = file
          .replaceFirst(RegExp(r',\d+\],"speed"'), ',null],"speed"')
          .replaceFirst(RegExp(r',[\d.]+\],"weather"'), ',null],"weather"')
          .replaceFirst(RegExp(r' [A-Z]+"\}\}'), ' -"}}');
      final record = await repository((_) async => http.Response(late, 200))
          .record();
      expect(record.days.last.share(Fleet.then), isNotNull);
      expect(record.days.last.share(Fleet.today), isNull);
      expect(record.days.last.weather, isNull);
      expect(record.days.last.windSpeed, isNull);
    });

    test('a day’s map is the weather at midday', () async {
      late Uri asked;
      final grid = await repository((request) async {
        asked = request.url;
        return sampleWeather(
          request,
          (place, hour) =>
              (speed: hour.hour, from: 270, pressure: 1000 + place),
        );
      }).middayWeather(DateTime.utc(2010, 9));
      expect(asked.host, 'archive-api.open-meteo.com');
      expect(asked.queryParameters['start_date'], '2010-09-01');
      expect(asked.queryParameters['end_date'], '2010-09-01');
      expect(grid.shape.points, hasLength(36));
      expect(grid.winds, hasLength(36));
      expect(grid.winds.map((wind) => wind.speed).toSet(), {12.0});
      expect(grid.pressures.last, 1035);
    });

    test('there is no map while part of it is missing', () async {
      final repo = repository(
        (request) async => sampleWeather(
          request,
          (place, _) => (speed: place == 7 ? null : 5, from: 0, pressure: 1010),
        ),
      );
      await expectLater(
        repo.middayWeather(DateTime.utc(2026, 12, 28)),
        throwsA(isA<UnexpectedResponse>()),
      );
    });
  });
}
