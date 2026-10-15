import '../../../../core/utils/result.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../entities/category.dart';
import '../entities/channel.dart';
import '../entities/content_type.dart';
import '../entities/epg_program.dart';
import '../entities/vod_detail.dart';
import '../entities/vod_item.dart';

abstract interface class CatalogRepository {
  Future<Result<List<Category>>> getCategories(PlaylistAccount account, ContentType type);
  Future<Result<List<Channel>>> getChannels(PlaylistAccount account);
  Future<Result<List<VodItem>>> getVodItems(PlaylistAccount account, ContentType type);
  Future<Result<MovieDetail>> getMovieDetail(PlaylistAccount account, VodItem item);
  Future<Result<SeriesDetail>> getSeriesDetail(PlaylistAccount account, VodItem item);
  Future<Result<List<EpgProgram>>> getEpg(PlaylistAccount account, Channel channel);

  /// Descarta o cache (memória e disco) da conta: "Recarregar" ou exclusão.
  Future<void> invalidate(String accountId);
}
