import '../domain/failures/failure.dart';
import 'json_client.dart';

/// JSON files that a scheduled job publishes beside the app.
final class PublishedFiles {
  const PublishedFiles(this._json, this._folder);

  final JsonClient _json;

  /// Null when the app does not know where they are.
  final Uri? _folder;

  /// Null when the file cannot be read.
  Future<Object?> read(String name) async {
    final folder = _folder;
    if (folder == null) return null;
    try {
      return await _json.get(folder.resolve('$name.json'));
    } on Failure {
      return null;
    } on FormatException {
      return null;
    }
  }
}
