import 'package:equatable/equatable.dart';

sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class ServerFailure extends Failure {
  const ServerFailure(super.message, {this.statusCode});

  final int? statusCode;

  @override
  List<Object?> get props => [message, statusCode];
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Sem conexão com o servidor']);
}

class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Usuário ou senha inválidos']);
}

class ParseFailure extends Failure {
  const ParseFailure([super.message = 'Resposta inválida do servidor']);
}

class CacheFailure extends Failure {
  const CacheFailure([super.message = 'Falha ao acessar dados locais']);
}
