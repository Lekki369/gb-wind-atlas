import 'package:gb_wind_atlas/core/infrastructure/copies.dart';

/// Copies on a pretend device.
final class MemoryStore implements CopyStore {
  final texts = <String, String>{};

  @override
  Future<String?> read(String name) async => texts[name];

  @override
  Future<void> write(String name, String text) async => texts[name] = text;
}
