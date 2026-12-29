import 'dart:convert';
import 'dart:io';

import 'package:gb_wind_atlas/core/infrastructure/bundled_files.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/elexon_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/open_meteo_service.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:gb_wind_atlas/features/forecast/infrastructure/forecast_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/grid_map_repository.dart';
import 'package:gb_wind_atlas/features/grid_map/infrastructure/weather_repository.dart';
import 'package:gb_wind_atlas/features/overview/infrastructure/generation_repository.dart';
import 'package:http/http.dart' as http;

/// Writes the copies that the app shows when a source is down.
///
/// It loads the data with the app's own code, so the copies always have the
/// format that the app expects. It starts from the copies in the folder or at
/// the address of the live ones. They are reused while they are fresh, and kept
/// when their source cannot be reached.
///
/// Usage: dart run tool/build_backup.dart FOLDER [https://example.com/data/]
Future<void> main(List<String> arguments) async {
  final folder = Directory(arguments.first);
  final client = http.Client();
  await buildBackup(
    folder: folder,
    live: arguments.length > 1 ? Uri.parse(arguments[1]) : null,
    json: JsonClient(client),
    now: () => DateTime.now().toUtc(),
  );
  client.close();
  for (final file in folder.listSync().whereType<File>()) {
    final body = jsonDecode(await file.readAsString());
    if (body case {'fetchedAt': final String fetchedAt}) {
      stdout.writeln('${file.uri.pathSegments.last}, made at $fetchedAt');
    }
  }
}

Future<void> buildBackup({
  required Directory folder,
  required JsonClient json,
  required DateTime Function() now,
  Uri? live,
}) async {
  await folder.create(recursive: true);
  final bundled = BundledFiles((path) => File(path).readAsString());
  final published = PublishedFiles(json, live);
  final copies = Copies(
    store: _FolderStore(folder, published),
    published: published,
  );
  final elexon = ElexonService(json);
  final openMeteo = OpenMeteoService(json);

  final farms = await GridMapRepository(
    bundled: bundled,
    service: elexon,
  ).windFarms();
  await WeatherRepository(
    service: openMeteo,
    copies: copies,
    now: now,
  ).latest(farms);
  final generation = await GenerationRepository(
    service: elexon,
    copies: copies,
    now: now,
  ).latest();
  // The forecasts cover the same week as the generation.
  final start = generation.toNullable()?.snapshots.first.start;
  if (start == null) return;
  final forecasts = ForecastRepository(
    bundled: bundled,
    copies: copies,
    elexon: elexon,
    openMeteo: openMeteo,
    now: now,
  );
  await forecasts.official(start);
  await forecasts.dayAheadWind(farms, start);
  await forecasts.turnedDown((await forecasts.model()).units, start);
}

/// Keeps each copy in a JSON file.
final class _FolderStore implements CopyStore {
  const _FolderStore(this._folder, this._live);

  final Directory _folder;
  final PublishedFiles _live;

  File _file(String name) => File('${_folder.path}/$name.json');

  @override
  Future<String?> read(String name) async {
    final file = _file(name);
    if (await file.exists()) return file.readAsString();
    final live = await _live.read(name);
    if (live == null) return null;
    final text = jsonEncode(live);
    await write(name, text);
    return text;
  }

  @override
  Future<void> write(String name, String text) =>
      _file(name).writeAsString(text);
}
