import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gb_wind_atlas/core/domain/failures/failure.dart';
import 'package:gb_wind_atlas/core/infrastructure/copies.dart';
import 'package:gb_wind_atlas/core/infrastructure/json_client.dart';
import 'package:gb_wind_atlas/core/infrastructure/published_files.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/memory_store.dart';

void main() {
  late MemoryStore device;
  late List<Uri> asked;

  setUp(() {
    device = MemoryStore();
    asked = [];
  });

  /// The value is the day of December that it was made.
  String copy(int day) => jsonEncode({'day': day});

  /// Loads the value 28 from the source, unless [failure] stops it.
  Future<Object> load({
    Object? failure,
    String? published,
    bool fresh = false,
  }) async {
    final copies = Copies(
      store: device,
      published: PublishedFiles(
        JsonClient(
          MockClient((request) async {
            asked.add(request.url);
            return http.Response(
              published ?? '',
              published == null ? 404 : 200,
            );
          }),
        ),
        Uri.parse('https://example.com/atlas/data/'),
      ),
    );
    final result = await copies.load<int>(
      name: 'part.name',
      decode: (json) => switch (json) {
        {'day': final int day} => day,
        _ => throw const FormatException('No day.'),
      },
      encode: (day) => {'day': day},
      fetchedAt: (day) => DateTime.utc(2026, 12, day),
      isFresh: (_) => fresh,
      fetch: (_) async => failure == null ? 28 : throw failure,
    );
    return result.fold((failure) => failure, (day) => day);
  }

  test('stores what the source sent', () async {
    device.texts['part.name'] = copy(20);
    expect(await load(published: copy(21)), 28);
    expect(device.texts['part.name'], copy(28));
    expect(asked, isEmpty, reason: 'the source was up');
  });

  test('uses a fresh copy without asking the source', () async {
    device.texts['part.name'] = copy(20);
    expect(await load(fresh: true), 20);
  });

  test('uses the newer copy when the source is down', () async {
    for (final failure in [
      const ServiceUnavailable(),
      const FormatException('Not JSON.'),
    ]) {
      device.texts['part.name'] = copy(20);
      expect(await load(failure: failure, published: copy(27)), 27);
      expect(await load(failure: failure, published: copy(19)), 20);
      expect(await load(failure: failure), 20);
      device.texts.clear();
      expect(await load(failure: failure, published: copy(27)), 27);
      expect(device.texts, isEmpty, reason: 'it came from the site');
    }
    expect(asked.toSet(), {
      Uri.parse('https://example.com/atlas/data/part.name.json'),
    });
  });

  test('says why when there is no copy', () async {
    expect(
      await load(failure: const RequestTimedOut()),
      isA<RequestTimedOut>(),
    );
    expect(
      await load(failure: const FormatException('Not JSON.')),
      isA<UnexpectedResponse>(),
    );
  });

  test('ignores copies that it cannot read', () async {
    for (final unreadable in ['{"day":"soon"}', 'not json', '[]']) {
      device.texts['part.name'] = unreadable;
      expect(
        await load(failure: const ServiceUnavailable(), published: unreadable),
        isA<ServiceUnavailable>(),
      );
      expect(await load(fresh: true), 28);
    }
  });
}
