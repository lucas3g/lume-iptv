import '../../../../core/error/exceptions.dart';
import '../../domain/entities/account_info.dart';

abstract final class AccountInfoModel {
  /// Converte o `user_info` do player_api.php.
  static AccountInfo fromXtream(Map<String, dynamic> userInfo) {
    final exp = int.tryParse('${userInfo['exp_date'] ?? ''}');
    return AccountInfo(
      status: '${userInfo['status'] ?? 'Unknown'}',
      expiresAt: exp == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(exp * 1000),
      maxConnections: int.tryParse('${userInfo['max_connections'] ?? ''}'),
      activeConnections: int.tryParse('${userInfo['active_cons'] ?? ''}'),
      isTrial: '${userInfo['is_trial']}' == '1',
    );
  }

  static Map<String, dynamic> userInfoOrThrow(dynamic body) {
    if (body is! Map<String, dynamic>) throw const ParseException();
    final info = body['user_info'];
    if (info is! Map<String, dynamic>) throw const ParseException();
    return info;
  }
}
