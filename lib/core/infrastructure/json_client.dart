import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/failures/failure.dart';

final class JsonClient {
  const JsonClient(this._client);

  final http.Client _client;

  /// Throws a [Failure] when the request fails and a [FormatException] when
  /// the body is not JSON.
  Future<Object?> get(Uri uri) async {
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const RequestTimedOut();
    } on http.ClientException {
      throw const ServiceUnavailable();
    }
    if (response.statusCode != 200) throw const ServiceUnavailable();
    return jsonDecode(utf8.decode(response.bodyBytes));
  }
}
