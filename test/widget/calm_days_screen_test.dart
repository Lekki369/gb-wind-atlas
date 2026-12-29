import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/infrastructure/providers.dart';
import 'package:gb_wind_atlas/core/presentation/theme/app_theme.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/calm_record.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/weather_type.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/wind_day.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/providers/calm_days_providers.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/screens/calm_days_screen.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/widgets/calendar_layout.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/widgets/year_calendar.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/grid_map_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/providers/grid_map_providers.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/widgets/pressure_layer.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../support/calm_samples.dart';
import '../support/weather_samples.dart';

void main() {
  const high = WeatherType(system: PressureSystem.high);

  /// Four calm days in 2016, and two at the end of 2025. In 2026, one in March
  /// and five in November, which are dark too. The calmest is 8 November, and only
  /// that one would be calm with today's wind farms.
  final special = [
    for (var n = 1; n <= 4; n++)
      sampleDay(DateTime.utc(2016, 6, 2 * n), share: 11),
    sampleDay(DateTime.utc(2025, 12, 30), share: 9),
    sampleDay(DateTime.utc(2025, 12, 31), share: 7),
    sampleDay(DateTime.utc(2026, 3, 3), share: 8, speed: 4, weather: high),
    for (final (n, share) in const [6, 4, 2, 4, 6].indexed)
      sampleDay(
        DateTime.utc(2026, 11, 6 + n),
        share: share,
        solar: 3,
        today: share == 2 ? 5 : 20,
        speed: 3,
        weather: high,
      ),
  ];
  CalmRecord until(DateTime last) => sampleRecord(last, special);

  late Land land;
  late bool online;

  /// The days whose weather was asked for.
  late List<String> asked;

  setUpAll(() async {
    final container = ProviderContainer();
    land = await container.read(landProvider.future);
    container.dispose();
  });

  setUp(() {
    online = true;
    asked = [];
  });

  Future<void> open(
    WidgetTester tester, {
    CalmRecord? record,
    Size size = const Size(1200, 2600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      asked.add(request.url.queryParameters['start_date']!);
      return online
          ? sampleWeather(
              request,
              (place, _) => (speed: 5, from: 270, pressure: 1000 + place),
            )
          : http.Response('', 503);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          httpClientProvider.overrideWithValue(client),
          landProvider.overrideWith((_) => land),
          calmRecordProvider.overrideWith(
            (_) => record ?? until(DateTime.utc(2026, 11, 30)),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(body: CalmDaysScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Finder choice(Fleet fleet) => find.descendant(
    of: find.byType(SegmentedButton<Fleet>),
    matching: find.text(fleet.label),
  );

  Offset placeOf(WidgetTester tester, DateTime date) {
    final area = tester.getRect(find.byType(YearCalendar));
    final layout = CalendarLayout(year: date.year, width: area.width);
    return area.topLeft + layout.rectOf(date).center;
  }

  bool isEnabled(WidgetTester tester, String tooltip) =>
      tester
          .widget<IconButton>(
            find.ancestor(
              of: find.byTooltip(tooltip),
              matching: find.byType(IconButton),
            ),
          )
          .onPressed !=
      null;

  testWidgets('opens on this year and its calmest day', (tester) async {
    await open(tester);
    expect(find.text('Calm days in 2026, so far'), findsOneWidget);
    expect(find.text('6 days'), findsOneWidget);
    expect(
      find.textContaining('Ten years earlier, there were 4.'),
      findsOneWidget,
    );
    expect(
      find.text(
        '2026 has had 6 calm days so far, and 5 were dark too. The longest '
        'spell was 5 days, from 6 Nov.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sun 8 Nov 2026'), findsOneWidget);
    expect(
      find.text(
        'Calm and dark. Wind made 2.0% of Britain’s electricity. It is the '
        'calmest day of 2026 so far.',
      ),
      findsOneWidget,
    );
    expect(find.text('0.8 GW'), findsOneWidget);
    expect(find.text('2.0% of supply'), findsOneWidget);
    expect(find.text('1.2 GW'), findsOneWidget);
    expect(find.text('3.0 m/s'), findsOneWidget);
    expect(find.text('7 mph at the wind farms'), findsOneWidget);
    expect(find.text('1.5 GW'), findsOneWidget);
    expect(find.text('5.0% of what is used now'), findsOneWidget);
    expect(find.text('High pressure over Britain'), findsOneWidget);
  });

  testWidgets('shows the same days with today’s wind farms', (tester) async {
    await open(tester);
    expect(find.textContaining('Calm and dark: solar'), findsOneWidget);
    await tap(tester, choice(Fleet.today));
    expect(
      find.text('With today’s wind farms, 2026 would have had 1 calm day.'),
      findsOneWidget,
    );
    expect(find.textContaining('Calm and dark: solar'), findsNothing);
    expect(find.text('Sun 8 Nov 2026'), findsOneWidget);
    expect(
      find.text(
        'Calm. Today’s wind farms would have made 5.0% of the electricity '
        'that Britain uses now. It would be the calmest day of 2026 so far.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('steps through the years and jumps to one', (tester) async {
    await open(tester);
    expect(isEnabled(tester, 'Next year'), isFalse);
    await tap(tester, find.byTooltip('Previous year'));
    expect(
      find.text(
        '2025 had 2 calm days. The longest spell was 2 days, from 30 Dec.',
      ),
      findsOneWidget,
    );
    expect(find.text('Wed 31 Dec 2025'), findsOneWidget);

    await tap(tester, find.byTooltip('Choose a year'));
    await tap(tester, find.text('2016').last);
    expect(find.text('2016 had 4 calm days.'), findsOneWidget);
    expect(isEnabled(tester, 'Previous year'), isFalse);
    expect(isEnabled(tester, 'Next year'), isTrue);
  });

  for (final size in const [Size(1200, 2600), Size(390, 3600)]) {
    testWidgets('a tap on the calendar shows that day at $size', (
      tester,
    ) async {
      await open(tester, size: size);
      await tester.tapAt(placeOf(tester, DateTime.utc(2026, 3, 3)));
      await tester.pumpAndSettle();
      expect(find.text('Tue 3 Mar 2026'), findsOneWidget);
      expect(
        find.text('Calm. Wind made 8.0% of Britain’s electricity.'),
        findsOneWidget,
      );
      expect(find.text('8.0% from wind\nTue 3 Mar, calm'), findsOneWidget);

      // These days are not in the record yet.
      await tester.tapAt(placeOf(tester, DateTime.utc(2026, 12, 15)));
      await tester.pumpAndSettle();
      expect(find.text('Tue 3 Mar 2026'), findsOneWidget);
    });
  }

  testWidgets('the next day can be in another year', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('Previous year'));
    await tap(tester, find.byTooltip('Next day'));
    expect(find.text('Thu 1 Jan 2026'), findsOneWidget);
    expect(find.textContaining('2026 has had 6 calm days'), findsOneWidget);
    await tap(tester, find.byTooltip('Previous day'));
    expect(find.text('Wed 31 Dec 2025'), findsOneWidget);

    await tap(tester, find.byTooltip('Next year'));
    await tester.tapAt(placeOf(tester, DateTime.utc(2026, 11, 30)));
    await tester.pumpAndSettle();
    expect(find.text('Mon 30 Nov 2026'), findsOneWidget);
    expect(isEnabled(tester, 'Next day'), isFalse);
    expect(isEnabled(tester, 'Previous day'), isTrue);
  });

  testWidgets('arrow keys move by a day and by a month', (tester) async {
    await open(tester);
    await tester.tapAt(placeOf(tester, DateTime.utc(2026, 3, 30)));
    await tester.pumpAndSettle();
    for (final (key, date) in const [
      (LogicalKeyboardKey.arrowRight, 'Tue 31 Mar 2026'),
      (LogicalKeyboardKey.arrowDown, 'Thu 30 Apr 2026'),
      (LogicalKeyboardKey.arrowUp, 'Mon 30 Mar 2026'),
      (LogicalKeyboardKey.arrowLeft, 'Sun 29 Mar 2026'),
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(find.text(date), findsOneWidget);
    }
  });

  testWidgets('each day’s map is asked for once', (tester) async {
    await open(tester);
    expect(asked, ['2026-11-08']);
    expect(find.byType(PressureLayer), findsOneWidget);
    // Days that are only stepped past are left out.
    for (var step = 0; step < 3; step++) {
      await tester.tap(find.byTooltip('Next day'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(asked, ['2026-11-08', '2026-11-11']);
    for (var step = 0; step < 3; step++) {
      await tester.tap(find.byTooltip('Previous day'));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.text('Sun 8 Nov 2026'), findsOneWidget);
    expect(asked, ['2026-11-08', '2026-11-11']);
  });

  testWidgets('a map that fails can be tried again', (tester) async {
    online = false;
    await open(tester);
    expect(find.text('The weather map could not be loaded.'), findsOneWidget);
    expect(find.byType(PressureLayer), findsNothing);
    // The rest of the day does not need it.
    expect(find.text('High pressure over Britain'), findsOneWidget);
    online = true;
    await tap(tester, find.text('Try again'));
    expect(find.text('The weather map could not be loaded.'), findsNothing);
    expect(find.byType(PressureLayer), findsOneWidget);

    // This day's map is not shown for the next day.
    online = false;
    await tap(tester, find.byTooltip('Next day'));
    expect(find.text('The weather map could not be loaded.'), findsOneWidget);
    expect(find.byType(PressureLayer), findsNothing);
  });

  testWidgets('says which numbers of a new day are not in yet', (tester) async {
    final last = DateTime.utc(2026, 11, 30);
    await open(
      tester,
      record: sampleRecord(last, [
        ...special,
        sampleDay(last, share: 40, today: null, speed: null, weather: null),
        sampleDay(DateTime.utc(2026, 11, 29), share: null),
      ]),
    );
    await tester.tapAt(placeOf(tester, last));
    await tester.pumpAndSettle();
    expect(find.text('16.0 GW'), findsOneWidget);
    expect(find.text('Not known yet'), findsNWidgets(2));
    expect(
      find.text('The type of weather for this day is not in yet.'),
      findsOneWidget,
    );
    await tap(tester, find.byTooltip('Previous day'));
    expect(
      find.text('The numbers for this day are not in yet.'),
      findsOneWidget,
    );
  });

  testWidgets('lists the calm days with their weather', (tester) async {
    await open(tester);
    await tap(tester, find.text('List the calm days'));
    final table = tester.widget<DataTable>(find.byType(DataTable));
    List<String?> cells(DataRow row) => [
      for (final cell in row.cells) (cell.child as Text).data,
    ];
    expect(table.rows, hasLength(6));
    expect(cells(table.rows.first), [
      'Tue 3 Mar',
      '8.0%',
      '3.2 GW',
      '4.0 m/s (9 mph)',
      'High pressure over Britain',
    ]);
  });

  testWidgets('a year that has just begun is not in the chart', (tester) async {
    await open(tester, record: until(DateTime.utc(2027, 1, 10)));
    expect(find.text('Calm days in 2026'), findsOneWidget);
    final chart = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(
      [for (final line in chart.lineBarsData) line.spots.length],
      [11, 11],
    );
    expect(chart.lineBarsData.first.spots.last.y, 6);
    expect(chart.lineBarsData.last.spots.last.y, 1);
    expect(
      find.textContaining('would have had 0 to 1 calm days'),
      findsOneWidget,
    );
    await tap(tester, find.text('Show the numbers'));
    expect(find.text('2027, so far'), findsOneWidget);
  });

  for (final size in const [Size(320, 800), Size(844, 390)]) {
    testWidgets('fits a screen of $size with every part open', (tester) async {
      await open(tester, size: size);
      await tester.ensureVisible(choice(Fleet.today));
      await tap(tester, choice(Fleet.today));
      for (final title in ['List the calm days', 'Show the numbers']) {
        await tester.ensureVisible(find.text(title));
        await tap(tester, find.text(title));
      }
      expect(tester.takeException(), isNull);
      final calendar = tester.getRect(find.byType(YearCalendar));
      expect(calendar.left, greaterThan(0));
      expect(calendar.right, lessThan(size.width));
    });
  }
}
