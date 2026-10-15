import '../../domain/entities/playlist_account.dart';

abstract final class PlaylistAccountModel {
  static PlaylistAccount fromJson(Map<String, dynamic> json) => PlaylistAccount(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    type: PlaylistType.values.byName(json['type'] as String? ?? 'm3u'),
    url: json['url'] as String? ?? '',
    username: json['username'] as String? ?? '',
    password: json['password'] as String? ?? '',
  );

  static Map<String, dynamic> toJson(PlaylistAccount a) => {
    'id': a.id,
    'name': a.name,
    'type': a.type.name,
    'url': a.url,
    'username': a.username,
    'password': a.password,
  };
}
