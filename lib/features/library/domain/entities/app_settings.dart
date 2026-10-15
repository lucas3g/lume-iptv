import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/content_type.dart';

class AppSettings extends Equatable {
  const AppSettings({
    this.streamFormat = StreamFormat.ts,
    this.pinCode = '0000',
  });

  final StreamFormat streamFormat;
  final String pinCode;

  AppSettings copyWith({StreamFormat? streamFormat, String? pinCode}) => AppSettings(
        streamFormat: streamFormat ?? this.streamFormat,
        pinCode: pinCode ?? this.pinCode,
      );

  @override
  List<Object?> get props => [streamFormat, pinCode];
}

/// Categorias ocultas/bloqueadas de uma conta. Chaves no formato `tipo:id`.
class CategoryPrefs extends Equatable {
  const CategoryPrefs({this.hidden = const {}, this.locked = const {}, this.unlockedAdult = const {}});

  final Set<String> hidden;
  final Set<String> locked;

  /// Categorias adultas que o usuário desbloqueou explicitamente.
  final Set<String> unlockedAdult;

  static String keyOf(ContentType type, String categoryId) => '${type.name}:$categoryId';

  @override
  List<Object?> get props => [hidden, locked, unlockedAdult];
}
