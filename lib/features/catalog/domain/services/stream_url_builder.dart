import '../../../account/domain/entities/playlist_account.dart';
import '../entities/channel.dart';
import '../entities/content_type.dart';
import '../entities/epg_program.dart';
import '../entities/vod_detail.dart';
import '../entities/vod_item.dart';

/// Regras de montagem de URL do Xtream Codes (iguais às do app original).
/// Para playlists M3U usa a URL direta do item.
class StreamUrlBuilder {
  const StreamUrlBuilder();

  String _base(PlaylistAccount a, String kind) =>
      '${a.url}/$kind/${Uri.encodeComponent(a.username)}/${Uri.encodeComponent(a.password)}';

  String live(PlaylistAccount a, Channel c, StreamFormat format) {
    if (!a.isXtream) return c.directUrl ?? '';
    return switch (format) {
      StreamFormat.ts => '${_base(a, 'live')}/${c.id}.ts',
      StreamFormat.m3u8 => '${_base(a, 'live')}/${c.id}.m3u8',
      StreamFormat.auto =>
        '${a.url}/${Uri.encodeComponent(a.username)}/${Uri.encodeComponent(a.password)}/${c.id}',
    };
  }

  String movie(PlaylistAccount a, VodItem m, {String? extension}) {
    if (!a.isXtream) return m.directUrl ?? '';
    final ext = extension ?? m.containerExtension ?? 'mp4';
    return '${_base(a, 'movie')}/${m.id}.$ext';
  }

  String episode(PlaylistAccount a, Episode e) {
    if (e.directUrl != null && e.directUrl!.isNotEmpty) return e.directUrl!;
    return '${_base(a, 'series')}/${e.id}.${e.containerExtension ?? 'mp4'}';
  }

  /// /timeshift/U/P/{duração_min}/{yyyy-MM-dd:HH-mm}/{id}.ts
  String catchup(PlaylistAccount a, Channel c, EpgProgram p) {
    String two(int v) => v.toString().padLeft(2, '0');
    final s = p.start;
    final start = '${s.year}-${two(s.month)}-${two(s.day)}:${two(s.hour)}-${two(s.minute)}';
    return '${_base(a, 'timeshift')}/${p.length.inMinutes}/$start/${c.id}.ts';
  }
}
