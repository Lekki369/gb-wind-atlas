/// The project's page on GitHub. The site's build sets it.
final Uri? sourceCode = switch (const String.fromEnvironment('SOURCE_CODE')) {
  '' => null,
  final address => Uri.parse(address),
};
