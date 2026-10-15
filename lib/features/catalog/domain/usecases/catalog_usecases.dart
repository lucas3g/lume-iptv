import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/result.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../entities/category.dart';
import '../entities/channel.dart';
import '../entities/content_type.dart';
import '../entities/epg_program.dart';
import '../entities/vod_detail.dart';
import '../entities/vod_item.dart';
import '../repositories/catalog_repository.dart';

class CatalogParams {
  const CatalogParams(this.account, this.type);

  final PlaylistAccount account;
  final ContentType type;
}

class ItemParams<T> {
  const ItemParams(this.account, this.item);

  final PlaylistAccount account;
  final T item;
}

class GetCategories implements UseCase<List<Category>, CatalogParams> {
  const GetCategories(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<List<Category>>> call(CatalogParams p) =>
      _repo.getCategories(p.account, p.type);
}

class GetChannels implements UseCase<List<Channel>, PlaylistAccount> {
  const GetChannels(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<List<Channel>>> call(PlaylistAccount account) => _repo.getChannels(account);
}

class GetVodItems implements UseCase<List<VodItem>, CatalogParams> {
  const GetVodItems(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<List<VodItem>>> call(CatalogParams p) => _repo.getVodItems(p.account, p.type);
}

class GetMovieDetail implements UseCase<MovieDetail, ItemParams<VodItem>> {
  const GetMovieDetail(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<MovieDetail>> call(ItemParams<VodItem> p) =>
      _repo.getMovieDetail(p.account, p.item);
}

class GetSeriesDetail implements UseCase<SeriesDetail, ItemParams<VodItem>> {
  const GetSeriesDetail(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<SeriesDetail>> call(ItemParams<VodItem> p) =>
      _repo.getSeriesDetail(p.account, p.item);
}

class GetChannelEpg implements UseCase<List<EpgProgram>, ItemParams<Channel>> {
  const GetChannelEpg(this._repo);

  final CatalogRepository _repo;

  @override
  Future<Result<List<EpgProgram>>> call(ItemParams<Channel> p) =>
      _repo.getEpg(p.account, p.item);
}

class InvalidateCatalog {
  const InvalidateCatalog(this._repo);

  final CatalogRepository _repo;

  Future<void> call(String accountId) => _repo.invalidate(accountId);
}
