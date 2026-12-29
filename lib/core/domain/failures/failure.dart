/// A known failure the app can respond to.
abstract base class Failure implements Exception {
  const Failure(this.code);

  final String code;
}

final class RequestTimedOut extends Failure {
  const RequestTimedOut() : super('request_timed_out');
}

final class ServiceUnavailable extends Failure {
  const ServiceUnavailable() : super('service_unavailable');
}

/// The service replied, but not with data the app can use.
final class UnexpectedResponse extends Failure {
  const UnexpectedResponse() : super('unexpected_response');
}
