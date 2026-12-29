import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'bundled_files.dart';
import 'copies.dart';
import 'elexon_service.dart';
import 'json_client.dart';
import 'open_meteo_service.dart';
import 'preferences_store.dart';
import 'published_files.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final jsonClientProvider = Provider<JsonClient>(
  (ref) => JsonClient(ref.watch(httpClientProvider)),
);

final elexonServiceProvider = Provider<ElexonService>(
  (ref) => ElexonService(ref.watch(jsonClientProvider)),
);

final openMeteoServiceProvider = Provider<OpenMeteoService>(
  (ref) => OpenMeteoService(ref.watch(jsonClientProvider)),
);

final bundledFilesProvider = Provider<BundledFiles>(
  (ref) => BundledFiles(rootBundle.loadString),
);

/// On the web, the files are in a folder beside the app. A phone app needs their
/// full address.
final publishedFilesProvider = Provider<PublishedFiles>((ref) {
  const address = String.fromEnvironment('PUBLISHED_FILES');
  final folder = address.isNotEmpty
      ? Uri.parse(address)
      : kIsWeb
      ? Uri.base.resolve('data/')
      : null;
  return PublishedFiles(ref.watch(jsonClientProvider), folder);
});

final copiesProvider = Provider<Copies>(
  (ref) => Copies(
    store: PreferencesStore(SharedPreferencesAsync()),
    published: ref.watch(publishedFilesProvider),
  ),
);

/// The current time in UTC. Tests replace it with a fixed time.
final clockProvider = Provider<DateTime Function()>(
  (ref) =>
      () => DateTime.now().toUtc(),
);
