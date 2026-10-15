class ServerException implements Exception {
  const ServerException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'ServerException($statusCode): $message';
}

class NetworkException implements Exception {
  const NetworkException([this.message = 'Network error']);

  final String message;
}

class AuthException implements Exception {
  const AuthException([this.message = 'Unauthorized']);

  final String message;
}

class ParseException implements Exception {
  const ParseException([this.message = 'Parse error']);

  final String message;
}
