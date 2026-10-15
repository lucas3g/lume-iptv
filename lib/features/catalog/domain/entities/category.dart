import 'package:equatable/equatable.dart';

class Category extends Equatable {
  const Category({required this.id, required this.name});

  final String id;
  final String name;

  /// Bloqueio automático de conteúdo adulto (regra do app original).
  bool get looksAdult {
    final n = name.toLowerCase();
    return const ['18+', 'porn', 'xxx', 'adult'].any(n.contains);
  }

  @override
  List<Object?> get props => [id, name];
}
