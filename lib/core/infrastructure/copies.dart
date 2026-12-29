import 'dart:convert';

import 'package:fpdart/fpdart.dart';

import '../domain/failures/failure.dart';
import 'published_files.dart';

/// Text kept under a name.
abstract interface class CopyStore {
  Future<String?> read(String name);

  Future<void> write(String name, String text);
}

/// Loads data from its source and keeps a copy for when the source is down.
final class Copies {
  const Copies({required this.store, required this.published});

  final CopyStore store;

  /// Copies made by the scheduled job, under the same names.
  final PublishedFiles published;

  /// The stored copy while it is fresh, or else the source. When the source
  /// cannot be reached, the newer of the stored and the published copy.
  Future<Either<Failure, T>> load<T extends Object>({
    required String name,
    required T Function(Object? json) decode,
    required Object Function(T value) encode,
    required DateTime Function(T value) fetchedAt,
    required bool Function(T stored) isFresh,
    required Future<T> Function(T? stored) fetch,
  }) async {
    final text = await store.read(name);
    final stored = _orNull(
      () => text == null ? null : decode(jsonDecode(text)),
    );
    if (stored != null && isFresh(stored)) return Right(stored);

    final Failure failure;
    try {
      final value = await fetch(stored);
      await store.write(name, jsonEncode(encode(value)));
      return Right(value);
    } on Failure catch (reason) {
      failure = reason;
    } on FormatException {
      failure = const UnexpectedResponse();
    }

    final json = await this.published.read(name);
    final published = _orNull(() => json == null ? null : decode(json));
    return switch ((stored, published)) {
      (null, null) => Left(failure),
      (final only?, null) || (null, final only?) => Right(only),
      (final stored?, final published?) => Right(
        fetchedAt(published).isAfter(fetchedAt(stored)) ? published : stored,
      ),
    };
  }

  /// Null when a copy was written by an incompatible version of the app.
  static T? _orNull<T extends Object>(T? Function() decode) {
    try {
      return decode();
    } on FormatException {
      return null;
    }
  }
}
