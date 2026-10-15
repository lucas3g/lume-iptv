import 'package:equatable/equatable.dart';

/// Dados de assinatura retornados pelo servidor (user_info do Xtream).
class AccountInfo extends Equatable {
  const AccountInfo({
    required this.status,
    this.expiresAt,
    this.maxConnections,
    this.activeConnections,
    this.isTrial = false,
  });

  final String status;
  final DateTime? expiresAt;
  final int? maxConnections;
  final int? activeConnections;
  final bool isTrial;

  bool get isActive => status.toLowerCase() == 'active';

  @override
  List<Object?> get props => [
    status,
    expiresAt,
    maxConnections,
    activeConnections,
    isTrial,
  ];
}
