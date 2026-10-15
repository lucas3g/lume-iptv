import 'package:equatable/equatable.dart';

import 'content_type.dart';

/// Item de lista de filmes ou séries.
class VodItem extends Equatable {
  const VodItem({
    required this.id,
    required this.name,
    required this.type,
    required this.categoryId,
    this.poster,
    this.year,
    this.rating,
    this.added,
    this.containerExtension,
    this.directUrl,
  });

  final String id;
  final String name;
  final ContentType type;
  final String categoryId;
  final String? poster;
  final String? year;
  final double? rating;
  final int? added;
  final String? containerExtension;
  final String? directUrl;

  @override
  List<Object?> get props => [id, type];
}
