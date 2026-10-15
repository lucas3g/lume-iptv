import 'package:equatable/equatable.dart';

enum PlaylistType { xtream, m3u }

/// Conta/playlist configurada pelo usuário (Xtream Codes ou URL M3U).
class PlaylistAccount extends Equatable {
  const PlaylistAccount({
    required this.id,
    required this.name,
    required this.type,
    required this.url,
    this.username = '',
    this.password = '',
  });

  final String id;
  final String name;
  final PlaylistType type;

  /// Xtream: host base (ex.: http://servidor:8080). M3U: URL completa da lista.
  final String url;
  final String username;
  final String password;

  bool get isXtream => type == PlaylistType.xtream;

  @override
  List<Object?> get props => [id, name, type, url, username, password];
}
