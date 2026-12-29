import 'dart:convert';

/// JSON files that come with the app.
final class BundledFiles {
  const BundledFiles(this._load);

  final Future<String> Function(String path) _load;

  Future<Object?> read(String name) async =>
      jsonDecode(await _load('assets/$name.json'));
}
