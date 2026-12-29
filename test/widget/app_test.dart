import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/providers.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/core/presentation/widgets/source_link.dart';
import 'package:gb_wind_atlas/features/calm_days/domain/models/calm_record.dart';
import 'package:gb_wind_atlas/features/calm_days/presentation/providers/calm_days_providers.dart';
import 'package:gb_wind_atlas/features/climate/presentation/providers/climate_providers.dart';
import 'package:gb_wind_atlas/features/forecast/domain/models/wind_model.dart';
import 'package:gb_wind_atlas/features/forecast/presentation/providers/forecast_providers.dart';
import 'package:gb_wind_atlas/features/grid_map/domain/models/wind_farm.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/grid_map_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/providers/grid_map_providers.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/widgets/cable_layer.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/widgets/pressure_layer.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/widgets/wind_layer.dart';
import 'package:gb_wind_atlas/features/grid_map/presentation/widgets/wind_map.dart';
import 'package:gb_wind_atlas/features/overview/domain/models/interconnector.dart';
import 'package:gb_wind_atlas/features/overview/presentation/widgets/overview_panel.dart';
import 'package:gb_wind_atlas/main.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../support/forecast_samples.dart';
import '../support/generation_samples.dart';
import '../support/weather_samples.dart';

/// Large files load in an isolate, which the test clock cannot wait for.
typedef Files = ({
  CalmRecord calmDays,
  ElNinoPage elNino,
  Land land,
  List<WindFarm> farms,
});

void main() {
  final latest = DateTime.utc(2026, 12, 28, 17);
  final earlier = latest.subtract(const Duration(minutes: 30));
  late bool online;
  late bool plansOnline;
  late bool weatherOnline;
  late DateTime first;
  late int Function(DateTime start) wind;
  late double? Function(DateTime start) price;
  late Map<String, int> megawatts;
  late DateTime now;
  late WindModel model;
  late Files files;

  /// Parts of the addresses that do not answer.
  late Set<String> down;

  /// Files beside the app, by name.
  late Map<String, String> published;
  late List<Uri> requests;

  setUpAll(() async {
    final container = ProviderContainer();
    files = (
      calmDays: await container.read(calmRecordProvider.future),
      elNino: await container.read(elNinoPageProvider.future),
      land: await container.read(landProvider.future),
      farms: await container.read(windFarmsProvider.future),
    );
    container.dispose();
  });

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    online = true;
    plansOnline = true;
    weatherOnline = true;
    megawatts = {...sampleMegawatts};
    now = latest.add(const Duration(minutes: 40));
    model = sampleModel();
    down = {};
    published = {};
    requests = [];
    first = earlier;
    wind = (start) => start == latest ? megawatts['WIND']! : 8000;
    price = (start) => start == latest ? 60 : 80;
  });

  /// 12 m/s from the south-west at 17:00, and 8 m/s from the west at any other
  /// time. The weather is large, so tests that share a clock share an answer.
  final weatherAnswers = <Uri, http.Response>{};
  http.Response openMeteo(http.Request request) =>
      weatherAnswers[request.url] ??= sampleWeather(
        request,
        (place, hour) => hour == latest
            ? (speed: 12, from: 225, pressure: 1000 + place / 10)
            : (speed: 8, from: 270, pressure: 1010 + place / 10),
      );

  /// Two half hours, unless a test moves [first]: 8 GW of wind at £80, then
  /// 10 GW at £60. Every unit plans 100 MW, then 150 MW. The grid turns 1 GW
  /// down all the time.
  ///
  /// The official forecast is always 9 GW. A day ahead, the wind was forecast
  /// to be 10 m/s at every farm, which is half power for the sample model.
  Future<http.Response> answer(http.Request request) async {
    requests.add(request.url);
    if (!online) throw http.ClientException('offline');
    if (request.url.host == 'example.com') {
      final file = published[request.url.pathSegments.last];
      return http.Response(file ?? '', file == null ? 404 : 200);
    }
    if (down.any('${request.url}'.contains)) return http.Response('', 503);
    if (request.url.host == 'archive-api.open-meteo.com') {
      return openMeteo(request);
    }
    if (request.url.host == 'api.open-meteo.com') {
      return weatherOnline ? openMeteo(request) : http.Response('', 503);
    }
    if (request.url.host == 'previous-runs-api.open-meteo.com') {
      return sampleDayAheadWind(request, (_, _) => 10);
    }
    if (request.url.path.endsWith('WINDFOR/stream')) {
      return sampleOfficial(request, (_, _) => 9000);
    }
    final starts = [
      for (
        var start = first;
        !start.isAfter(latest);
        start = start.add(const Duration(minutes: 30))
      )
        start,
    ];
    final Object body;
    if (request.url.path.endsWith('PN/stream')) {
      if (!plansOnline) return http.Response('', 503);
      body = [
        for (final unit in request.url.queryParametersAll['bmUnit']!)
          for (final (start, level) in [(earlier, 100), (latest, 150)])
            {
              'bmUnit': unit,
              'timeFrom': start.toIso8601String(),
              'timeTo': start
                  .add(const Duration(minutes: 30))
                  .toIso8601String(),
              'levelFrom': level,
              'levelTo': level,
            },
      ];
    } else if (request.url.path.contains('acceptance/volumes')) {
      final day = request.url.pathSegments.last;
      body = {
        'data': [
          for (final start in starts)
            if (start.toIso8601String().startsWith(day))
              {
                'startTime': start.toIso8601String(),
                'totalVolumeAccepted': -500,
              },
        ],
      };
    } else if (request.url.path.endsWith('MID/stream')) {
      body = [
        for (final start in starts)
          {
            'dataProvider': 'APXMIDP',
            'startTime': start.toIso8601String(),
            'price': price(start) ?? 0,
            'volume': price(start) == null ? 0 : 900,
          },
      ];
    } else if (request.url.path.endsWith('FUELHH')) {
      body = {
        'data': [
          for (final start in starts)
            for (final MapEntry(:key, :value) in megawatts.entries)
              {
                'startTime': start.toIso8601String(),
                'fuelType': key,
                'generation': key == 'WIND' ? wind(start) : value,
              },
        ],
      };
    } else {
      body = {
        'data': [
          for (final start in starts)
            {
              'startTime': start.toIso8601String(),
              'initialDemandOutturn': 32000,
            },
        ],
      };
    }
    return http.Response(jsonEncode(body), 200);
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
    bool motion = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The map never settles while its blades turn.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: !motion);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          httpClientProvider.overrideWithValue(MockClient(answer)),
          clockProvider.overrideWithValue(() => now),
          publishedFilesProvider.overrideWithValue(
            PublishedFiles(
              JsonClient(MockClient(answer)),
              Uri.parse('https://example.com/data/'),
            ),
          ),
          calmRecordProvider.overrideWith((_) => files.calmDays),
          elNinoPageProvider.overrideWith((_) => files.elNino),
          landProvider.overrideWith((_) => files.land),
          windFarmsProvider.overrideWith((_) => files.farms),
          turbinesProvider.overrideWith((_) => const []),
          windModelProvider.overrideWith((_) => model),
        ],
        child: const GbWindAtlasApp(),
      ),
    );
    if (motion) {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    } else {
      await tester.pumpAndSettle();
    }
  }

  /// On a phone, About is a button without a name.
  Future<void> openPage(WidgetTester tester, String name) async {
    final label = find.text(name);
    await tester.tap(label.evaluate().isEmpty ? find.byTooltip(name) : label);
    await tester.pumpAndSettle();
  }

  testWidgets('shows wind, its share, demand and imports', (tester) async {
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('50% of the electricity generated'), findsOneWidget);
    expect(find.text('17:00 to 17:30, 28 Dec'), findsOneWidget);
    expect(find.text('Latest reading'), findsOneWidget);
    expect(find.text('32.0 GW'), findsOneWidget);
    expect(find.text('Net imports'), findsOneWidget);
    expect(find.text('1.0 GW'), findsOneWidget);
    expect(find.text('£60.00 per MWh'), findsOneWidget);
    expect(find.text('Not generating: coal, oil'), findsOneWidget);
  });

  testWidgets('a missing source hides the share, not the wind', (tester) async {
    megawatts.remove('NUCLEAR');
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.textContaining('% of the electricity'), findsNothing);
    expect(find.text('Not reported'), findsOneWidget);
  });

  testWidgets('a first visit shows the published copies when all sources are '
      'down', (tester) async {
    first = DateTime.utc(2026, 12, 28);
    await open(tester);
    await openPage(tester, 'Forecast');
    final device = SharedPreferencesAsync();
    published = {
      for (final MapEntry(key: name, :value) in (await device.getAll()).entries)
        '$name.json': value! as String,
    };
    expect(published, hasLength(5));
    await device.clear();
    await tester.pumpWidget(const SizedBox());

    down = {'elexon', 'open-meteo'};
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('Could not update'), findsOneWidget);
    expect(find.textContaining('Could not load'), findsNothing);
    await openPage(tester, 'Forecast');
    expect(find.text('9.9 GW'), findsOneWidget);
    expect(find.text('9.0 GW'), findsOneWidget);
    expect(find.text('3.26 GW'), findsOneWidget);
  });

  testWidgets('marks an old reading as delayed', (tester) async {
    now = latest.add(const Duration(hours: 3));
    await open(tester);
    expect(find.text('Delayed'), findsOneWidget);
  });

  testWidgets('recovers after a failed first load', (tester) async {
    online = false;
    await open(tester);
    expect(find.text('No reading available'), findsOneWidget);
    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('10.0 GW'), findsOneWidget);
  });

  testWidgets('keeps the reading and says so when the network drops', (
    tester,
  ) async {
    await open(tester);
    online = false;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('Could not update'), findsOneWidget);
  });

  testWidgets('refreshes on its own every five minutes', (tester) async {
    await open(tester);
    megawatts['WIND'] = 12000;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('12.0 GW'), findsOneWidget);
  });

  testWidgets('refreshes when the app comes back to the front', (tester) async {
    await open(tester);
    await openPage(tester, 'Prices');
    price = (_) => 45;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('£45.00 per MWh'), findsOneWidget);
  });

  testWidgets('one half hour drives the figures, farms and cables', (
    tester,
  ) async {
    await open(tester);
    // Hornsea 2 has three units.
    expect(find.text('450 of 1,320'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous half hour'));
    await tester.pumpAndSettle();
    expect(find.text('8.0 GW'), findsOneWidget);
    expect(find.text('Replay'), findsOneWidget);
    expect(find.text('16:30 to 17:00, 28 Dec'), findsOneWidget);
    expect(find.text('300 of 1,320'), findsOneWidget);
    expect(find.text('£80.00 per MWh'), findsOneWidget);

    await tester.tap(find.text('Latest'));
    await tester.pumpAndSettle();
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('Latest reading'), findsOneWidget);
  });

  testWidgets('weather and power follow the replay together', (tester) async {
    first = DateTime.utc(2026, 12, 28, 16);
    await open(tester);
    const strong = '12.0 m/s from the south-west';
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('12.0 m/s (27 mph)'), findsOneWidget);
    expect(find.textContaining(strong), findsNWidgets(files.farms.length));

    // 16:30 to 17:00 shares the weather at 17:00, but not the power.
    await tester.tap(find.byTooltip('Previous half hour'));
    await tester.pumpAndSettle();
    expect(find.text('8.0 GW'), findsOneWidget);
    expect(find.text('12.0 m/s (27 mph)'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous half hour'));
    await tester.pumpAndSettle();
    expect(find.text('16:00 to 16:30, 28 Dec'), findsOneWidget);
    expect(find.text('8.0 m/s (18 mph)'), findsOneWidget);
    expect(find.textContaining(strong), findsNothing);

    await tester.tap(find.byKey(const ValueKey('rampion')));
    await tester.pumpAndSettle();
    expect(find.text('8.0 m/s (18 mph)'), findsOneWidget);
    expect(find.text('From the west'), findsOneWidget);
  });

  testWidgets('the weather can be hidden, along with its credit', (
    tester,
  ) async {
    await open(tester);
    Finder drawn(Type layer) => find.descendant(
      of: find.byType(layer),
      matching: find.byType(CustomPaint),
    );
    expect(drawn(WindLayer), findsOneWidget);
    expect(drawn(PressureLayer), findsOneWidget);
    expect(find.text('Weather: Open-Meteo'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide the weather'));
    await tester.pumpAndSettle();
    expect(drawn(WindLayer), findsNothing);
    expect(drawn(PressureLayer), findsNothing);
    expect(find.text('Weather: Open-Meteo'), findsNothing);
    expect(find.byTooltip('Show the weather'), findsOneWidget);
  });

  for (final size in const [Size(844, 390), Size(1024, 768), Size(1200, 900)]) {
    testWidgets('the map credit is clear of other marks at $size', (
      tester,
    ) async {
      await open(tester, size: size);
      final marks = [
        find.byTooltip('Start motion'),
        find.descendant(
          of: find.byType(CableLayer),
          matching: find.textContaining('France'),
        ),
      ];
      for (final credit in [
        'Weather: Open-Meteo',
        '© OpenStreetMap contributors',
      ]) {
        final area = tester.getRect(find.text(credit));
        expect(area.left, greaterThanOrEqualTo(0));
        expect(area.right, lessThanOrEqualTo(size.width));
        for (final mark in marks.where((mark) => mark.evaluate().isNotEmpty)) {
          expect(area.overlaps(tester.getRect(mark)), isFalse, reason: credit);
        }
      }
    });
  }

  testWidgets('no cable label runs under the panel or off the map', (
    tester,
  ) async {
    await open(tester, size: const Size(846, 937));
    final panel = tester.getRect(find.byType(OverviewPanel));
    for (final country in Interconnector.values.map((c) => c.country).toSet()) {
      final label = tester.getRect(
        find.descendant(
          of: find.byType(CableLayer),
          matching: find.textContaining(RegExp('^$country\n')),
        ),
      );
      expect(label.left, greaterThan(panel.right), reason: country);
      expect(label.right, lessThan(846), reason: country);
    }
  });

  testWidgets('losing the weather keeps the power figures', (tester) async {
    weatherOnline = false;
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('450 of 1,320'), findsOneWidget);
    expect(find.text('Not available'), findsOneWidget);
    expect(find.textContaining('m/s'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(WindLayer),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
    );

    // Refreshing asks for it again.
    weatherOnline = true;
    now = now.add(const Duration(minutes: 1));
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('12.0 m/s (27 mph)'), findsOneWidget);
  });

  testWidgets('playing goes from the first half hour to the newest', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byTooltip('Play the last seven days'));
    await tester.pump();
    expect(find.text('8.0 GW'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.byTooltip('Play the last seven days'), findsOneWidget);
  });

  testWidgets('a wind farm opens from the map and labels its plan', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('rampion')));
    await tester.pumpAndSettle();
    expect(find.text('300 MW planned'), findsOneWidget);
    expect(find.text('75% of its capacity'), findsOneWidget);
    expect(find.text('2017'), findsOneWidget);
    expect(find.textContaining('not a measurement'), findsOneWidget);

    await tester.tap(find.text('All of Great Britain'));
    await tester.pumpAndSettle();
    expect(find.text('10.0 GW'), findsOneWidget);
  });

  testWidgets('losing the plans keeps the national figures', (tester) async {
    plansOnline = false;
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('No plan of 1,320'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('rampion')));
    await tester.pumpAndSettle();
    expect(find.text('No plan available'), findsOneWidget);
  });

  testWidgets('the map fits again when the window changes size', (
    tester,
  ) async {
    await open(tester);
    Offset farm(String id) => tester.getCenter(find.byKey(ValueKey(id)));
    final (north, south) = (farm('beatrice'), farm('rampion'));

    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(farm('rampion').dx, inInclusiveRange(0, 390));
    expect((farm('rampion') - farm('beatrice')).distance, lessThan(400));

    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpAndSettle();
    expect(farm('beatrice'), within(distance: 1, from: north));
    expect(farm('rampion'), within(distance: 1, from: south));
  });

  testWidgets('the map fits a screen turned while it is still moving', (
    tester,
  ) async {
    await open(tester, motion: true);
    await tester.pump(const Duration(seconds: 1));
    Offset farm(String id) => tester.getCenter(find.byKey(ValueKey(id)));
    final (north, south) = (farm('beatrice'), farm('rampion'));

    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Show all of Great Britain'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    tester.view.physicalSize = const Size(1200, 900);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(farm('beatrice'), within(distance: 1, from: north));
    expect(farm('rampion'), within(distance: 1, from: south));
  });

  testWidgets('motion can be stopped', (tester) async {
    await open(tester, motion: true);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.tap(find.byTooltip('Stop motion'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Start motion'), findsOneWidget);
  });

  testWidgets('on a phone the sheet opens for the full figures', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 844));
    final map = tester.getRect(find.byType(WindMap));
    expect(find.text('10.0 GW').hitTestable(), findsOneWidget);
    expect(find.text('Grid demand').hitTestable(), findsNothing);
    await tester.tap(find.byTooltip('Show all figures'));
    await tester.pumpAndSettle();
    expect(find.text('Grid demand').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.byType(WindMap)), map);

    await tester.tap(find.byTooltip('Show the map'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('rampion')));
    await tester.pumpAndSettle();
    expect(find.text('300 MW planned').hitTestable(), findsOneWidget);
  });

  testWidgets('prices follow the replay and match a calculation by hand', (
    tester,
  ) async {
    // Yesterday: 47 half hours at £80 with 8 GW, and one at −£16 with 12 GW.
    final windy = DateTime.utc(2026, 12, 27, 2);
    first = DateTime.utc(2026, 12, 27);
    price = (start) => start == windy ? -16 : 80;
    wind = (start) => start == windy ? 12000 : 8000;
    await open(tester);
    await openPage(tester, 'Prices');
    expect(find.text('£80.00 per MWh'), findsOneWidget);
    // Both averages, for the day and again in the table.
    expect(find.text('£80.00'), findsNWidgets(4));
    expect(find.text('Price and wind on 28 Dec'), findsOneWidget);
    expect(find.textContaining('newest reading ends at 17:30'), findsOneWidget);
    expect(find.text('Same as the average price'), findsOneWidget);
    expect(find.text('Never'), findsOneWidget);

    await tester.ensureVisible(find.text('27 Dec'));
    await tester.tap(find.text('27 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('Price and wind on 27 Dec'), findsOneWidget);
    expect(find.text('Replay'), findsOneWidget);
    expect(find.text('17:00 to 17:30, 27 Dec'), findsOneWidget);
    // (47 x 80 - 16) / 48
    expect(find.text('£78.00'), findsNWidgets(2));
    // (47 x 80 x 8 - 16 x 12) / (47 x 8 + 12)
    expect(find.text('£77.03'), findsNWidgets(2));
    expect(find.text('£0.97 below the average price'), findsOneWidget);
    expect(find.text('02:00 to 02:30'), findsOneWidget);
    expect(find.text('0.5 hours'), findsOneWidget);
    expect(find.text('0.5 h'), findsOneWidget);
  });

  testWidgets('a day with a missing price shows no average', (tester) async {
    first = DateTime.utc(2026, 12, 27);
    price = (start) => start == DateTime.utc(2026, 12, 27, 2) ? null : 80;
    await open(tester);
    await openPage(tester, 'Prices');
    expect(find.text('No average'), findsNothing);
    expect(find.textContaining('A dash means'), findsOneWidget);

    await tester.ensureVisible(find.text('27 Dec'));
    await tester.tap(find.text('27 Dec'));
    await tester.pumpAndSettle();
    expect(find.text('No average'), findsNWidgets(2));
    expect(find.text('1 half hour is missing'), findsNWidgets(2));
  });

  testWidgets('losing the price feed keeps wind and says so', (tester) async {
    price = (_) => null;
    await open(tester);
    expect(find.text('10.0 GW'), findsOneWidget);
    expect(find.text('Not reported'), findsOneWidget);
    await openPage(tester, 'Prices');
    expect(find.text('Not reported'), findsOneWidget);
    expect(find.textContaining('With 10.0 GW of wind'), findsOneWidget);
  });

  testWidgets('tapping the chart moves the replay', (tester) async {
    first = DateTime.utc(2026, 12, 28);
    await open(tester);
    await openPage(tester, 'Prices');
    final chart = find.byType(LineChart).first;
    await tester.ensureVisible(chart);
    // The axis takes 44 of the width. Aim at the middle of 06:00 to 06:30.
    final area = tester.getRect(chart);
    await tester.tapAt(
      Offset(area.left + 44 + (area.width - 44) * 12.5 / 48, area.center.dy),
    );
    await tester.pumpAndSettle();
    expect(find.text('06:00 to 06:30, 28 Dec'), findsOneWidget);
  });

  testWidgets('scores both forecasts against what the wind could have done', (
    tester,
  ) async {
    first = DateTime.utc(2026, 12, 28);
    await open(tester);
    await openPage(tester, 'Forecast');
    expect(find.text('Wind power tomorrow, Tue 29 Dec'), findsOneWidget);
    // 8 m/s is 40% of 24,641 MW.
    expect(find.text('9.9 GW'), findsOneWidget);
    expect(find.text('9.0 GW'), findsOneWidget);
    expect(find.text('On average'), findsNWidgets(2));

    // From 01:00 to 16:00 the wind could have made 8 + 1 GW, and 10 GW around
    // 17:00. The official 9 GW was wrong once in 17 hours, by 1 GW.
    expect(find.text('The official forecast was closer'), findsOneWidget);
    expect(find.text('0.06 GW'), findsOneWidget);
    expect(find.text('0.06 GW too low'), findsOneWidget);
    // Ours was half of 24,641 MW: 3.32 GW too high for 16 hours and then 2.32.
    expect(find.text('3.26 GW'), findsOneWidget);
    expect(find.text('3.26 GW too high'), findsOneWidget);
    expect(find.textContaining('over 17 hours'), findsOneWidget);

    expect(find.text('1 Sep to 27 Dec 2026'), findsOneWidget);
    expect(find.text('Our forecast was closer'), findsOneWidget);
    expect(find.text('0.75 GW'), findsOneWidget);
    expect(find.textContaining('small enough to be chance'), findsOneWidget);
  });

  testWidgets('the table averages the hours that each day has', (tester) async {
    first = DateTime.utc(2026, 12, 28);
    await open(tester);
    await openPage(tester, 'Forecast');
    final show = find.text('Show the numbers').first;
    await tester.ensureVisible(show);
    await tester.tap(show);
    await tester.pumpAndSettle();
    final table = tester.widget<DataTable>(find.byType(DataTable).first);
    expect(
      [
        for (final row in table.rows)
          [for (final cell in row.cells) (cell.child as Text).data],
      ],
      [
        // 8 GW for 16 hours, then 9 GW around 17:00.
        ['Mon 28 Dec, so far', '8.1', '1.0', '9.0', '12.3'],
        ['Tue 29 Dec', '–', '–', '9.0', '9.9'],
      ],
    );
  });

  testWidgets('the forecast page says when its reading is old', (tester) async {
    now = latest.add(const Duration(hours: 3));
    await open(tester);
    await openPage(tester, 'Forecast');
    expect(find.text('Delayed'), findsOneWidget);
    expect(find.text('Wind power tomorrow, Tue 29 Dec'), findsOneWidget);

    now = latest.add(const Duration(hours: 10));
    online = false;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Could not update'), findsOneWidget);
    expect(find.text('Wind power on Tue 29 Dec'), findsOneWidget);
  });

  testWidgets('the forecast page ignores the timeline', (tester) async {
    await open(tester);
    await openPage(tester, 'Prices');
    await tester.tap(find.byTooltip('Previous half hour'));
    await tester.pumpAndSettle();
    expect(find.text('Replay'), findsOneWidget);
    await openPage(tester, 'Forecast');
    expect(find.text('Latest reading'), findsOneWidget);
  });

  testWidgets('says so when the official forecast wins the test', (
    tester,
  ) async {
    model = sampleModel(
      official: (error: 700, bias: 50),
      ours: (error: 900, bias: 0),
      gap: (low: 100, high: 300),
    );
    first = DateTime.utc(2026, 12, 28);
    await open(tester);
    await openPage(tester, 'Forecast');
    expect(find.text('The official forecast was closer'), findsNWidgets(2));
    expect(find.text('Our forecast was closer'), findsNothing);
    expect(find.text('0.90 GW'), findsOneWidget);
    expect(find.text('None'), findsOneWidget);
    expect(find.textContaining('chance'), findsNothing);
  });

  for (final (address, missing, tomorrow) in const [
    ('WINDFOR', 'the official forecast', ['9.9 GW', 'Not available']),
    (
      'previous-runs',
      'the wind behind our past forecasts',
      ['9.9 GW', '9.0 GW'],
    ),
    (
      '//api.open-meteo.com',
      'the wind behind our newest forecast',
      ['Not available', '9.0 GW'],
    ),
    (
      'acceptance/volumes',
      'how much power was turned down',
      ['9.9 GW', '9.0 GW'],
    ),
  ]) {
    testWidgets('the forecast page can lose $missing', (tester) async {
      first = DateTime.utc(2026, 12, 28);
      down = {address};
      await open(tester);
      await openPage(tester, 'Forecast');
      expect(find.text('Could not load $missing.'), findsOneWidget);
      for (final text in tomorrow) {
        expect(find.text(text), findsOneWidget);
      }
      // The newest wind is only for what comes next.
      final scored = address == '//api.open-meteo.com';
      expect(
        find.textContaining('There is no score until'),
        scored ? findsNothing : findsOneWidget,
      );

      down = {};
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not load'), findsNothing);
      expect(find.text('9.9 GW'), findsOneWidget);
      expect(find.text('9.0 GW'), findsOneWidget);
      expect(find.text('3.26 GW'), findsOneWidget);
    });
  }

  testWidgets('forecast data loads only when its page opens', (tester) async {
    bool asked(String address) =>
        requests.any((url) => '$url'.contains(address));
    const addresses = ['WINDFOR', 'previous-runs', 'acceptance/volumes'];
    await open(tester);
    expect(addresses.any(asked), isFalse);
    await openPage(tester, 'Forecast');
    expect(addresses.every(asked), isTrue);
  });

  testWidgets('El Niño page separates reports, forecasts and the weak link', (
    tester,
  ) async {
    await open(tester);
    await openPage(tester, 'El Niño');
    expect(find.text('Reported so far'), findsOneWidget);
    expect(find.text('Forecast for January to March'), findsOneWidget);
    expect(find.text('The direct link is weak'), findsOneWidget);
    expect(find.text('10.0 GW'), findsWidgets);

    await tester.tap(find.text('Traditional'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('includes long-term ocean warming'),
      findsOneWidget,
    );
  });

  testWidgets('the About page links to every source', (tester) async {
    await open(tester);
    await openPage(tester, 'About');
    final links = tester
        .widgetList<SourceLink>(find.byType(SourceLink))
        .map((link) => link.uri);
    expect(links.map((uri) => uri.scheme).toSet(), {'https'});
    expect(
      links.map((uri) => uri.host),
      containsAll([
        'bmrs.elexon.co.uk',
        'open-meteo.com',
        'www.gov.uk',
        'www.openstreetmap.org',
        'www.naturalearthdata.com',
        'www.cpc.ncep.noaa.gov',
        'wmo.int',
        'power.larc.nasa.gov',
        'hillol.de',
        'www.neso.energy',
        'stromnetz-live.de',
      ]),
    );
  });

  testWidgets('on a phone, About leads back to the page it came from', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 844));
    await openPage(tester, 'Prices');
    await openPage(tester, 'About');
    expect(find.text('About GB Wind Atlas'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('About GB Wind Atlas'), findsNothing);
    expect(find.text('£60.00 per MWh'), findsOneWidget);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
  });

  for (final size in const [
    Size(320, 800),
    Size(390, 800),
    Size(768, 1024),
    Size(800, 800),
    Size(844, 390),
  ]) {
    testWidgets('every page fits a screen of $size', (tester) async {
      await open(tester, size: size);
      expect(tester.takeException(), isNull);
      for (final page in ['Forecast', 'Prices', 'Calm days', 'El Niño']) {
        await openPage(tester, page);
        expect(tester.takeException(), isNull);
      }
      expect(
        find.byType(NavigationBar),
        size.width < 800 ? findsOneWidget : findsNothing,
      );
      await openPage(tester, 'About');
      expect(tester.takeException(), isNull);
      expect(find.text('About GB Wind Atlas'), findsOneWidget);
    });
  }

  // These load the real font, which stays loaded, so they come last. The test
  // font is much wider.
  for (final size in const [
    Size(320, 800),
    Size(360, 780),
    Size(360, 800),
    Size(375, 812),
    Size(390, 800),
    Size(390, 844),
    Size(412, 915),
    Size(430, 932),
    Size(768, 1024),
    Size(1280, 800),
  ]) {
    testWidgets('cable labels are clear of the map buttons at $size', (
      tester,
    ) async {
      await tester.runAsync(() {
        final roboto = FontLoader('Roboto');
        for (final weight in ['Regular', 'Medium', 'Bold']) {
          roboto.addFont(rootBundle.load('fonts/Roboto-$weight.ttf'));
        }
        return roboto.load();
      });
      await open(tester, size: size);
      final buttons = tester
          .getRect(find.byTooltip('Zoom in'))
          .expandToInclude(tester.getRect(find.byTooltip('Start motion')));
      final labels = {
        for (final country in Interconnector.values.map((c) => c.country))
          country: tester.getRect(
            find
                .ancestor(
                  of: find.descendant(
                    of: find.byType(CableLayer),
                    matching: find.textContaining(RegExp('^$country\n')),
                  ),
                  matching: find.byType(DecoratedBox),
                )
                .first,
          ),
      };
      for (final MapEntry(key: country, value: area) in labels.entries) {
        expect(area.overlaps(buttons), isFalse, reason: country);
        expect(area.left >= 0 && area.right <= size.width, isTrue);
        for (final other in labels.keys.where((name) => name != country)) {
          expect(
            area.overlaps(labels[other]!),
            isFalse,
            reason: '$country and $other',
          );
        }
      }
    });
  }
}
