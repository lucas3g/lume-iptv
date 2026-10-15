import 'package:equatable/equatable.dart';

class Channel extends Equatable {
  const Channel({
    required this.id,
    required this.num,
    required this.name,
    required this.categoryId,
    this.logo,
    this.epgId,
    this.hasArchive = false,
    this.directUrl,
  });

  final String id;
  final int num;
  final String name;
  final String categoryId;
  final String? logo;
  final String? epgId;
  final bool hasArchive;

  /// URL pronta (playlists M3U). Nulo para Xtream (montada pelo builder).
  final String? directUrl;

  @override
  List<Object?> get props => [id, num, name, categoryId];
}
