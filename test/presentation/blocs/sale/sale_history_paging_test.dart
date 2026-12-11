import 'package:flutter_pos/core/network/network_info.dart';
import 'package:flutter_pos/data/models/sale_models.dart';
import 'package:flutter_pos/data/models/sync_models.dart';
import 'package:flutter_pos/domain/repositories/sale_repository.dart';
import 'package:flutter_pos/presentation/blocs/sale/sale_bloc.dart';
import 'package:flutter_pos/presentation/blocs/sale/sale_event.dart';
import 'package:flutter_pos/presentation/blocs/sale/sale_state.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeNetwork implements NetworkInfo {
  bool online = true;
  @override
  bool get isConnected => online;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Serves pages of 50, so the list can run past the first page.
class PagingSaleRepository implements SaleRepository {
  PagingSaleRepository(this.total);
  final int total;
  final List<int> pagesAsked = [];
  Object? failWith;

  @override
  Future<List<Sale>> getRecentSales({int page = 0, int size = 20}) async {
    pagesAsked.add(page);
    if (failWith != null) throw failWith!;
    final from = page * size;
    if (from >= total) return const [];
    final to = (from + size) > total ? total : from + size;
    return [
      for (var i = from; i < to; i++)
        Sale(clientId: 'c$i', sessionId: 's1', totalAmount: 100, saleNumber: 'S-$i'),
    ];
  }

  @override
  Future<List<PendingSale>> getPendingSales() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeNetwork network;

  setUp(() => network = FakeNetwork());

  Future<SaleBloc> loaded(PagingSaleRepository repo) async {
    final bloc = SaleBloc(repo, network);
    bloc.add(const SaleRecentLoadRequested());
    await bloc.stream.firstWhere((s) => s.status == SaleStatus.loadedRecent);
    return bloc;
  }

  test('a full first page means there is more to ask for', () async {
    final repo = PagingSaleRepository(120);
    final bloc = await loaded(repo);

    expect(bloc.state.recent, hasLength(50));
    expect(bloc.state.recentHasMore, isTrue);
    expect(bloc.state.recentPage, 0);
    await bloc.close();
  });

  test('reaching the end appends the next page and keeps what is there',
      () async {
    final repo = PagingSaleRepository(120);
    final bloc = await loaded(repo);

    bloc.add(const SaleRecentMoreRequested());
    await bloc.stream.firstWhere((s) => s.recentPage == 1);

    expect(bloc.state.recent, hasLength(100));
    expect(bloc.state.recent.first.saleNumber, 'S-0');
    expect(bloc.state.recent.last.saleNumber, 'S-99');
    expect(bloc.state.recentHasMore, isTrue);
    expect(repo.pagesAsked, [0, 1]);
    await bloc.close();
  });

  test('a short page is the last one, and asking again does nothing', () async {
    final repo = PagingSaleRepository(70);
    final bloc = await loaded(repo);

    bloc.add(const SaleRecentMoreRequested());
    await bloc.stream.firstWhere((s) => s.recentPage == 1);
    expect(bloc.state.recent, hasLength(70));
    expect(bloc.state.recentHasMore, isFalse);

    // The screen fires this on every scroll frame, so it must be cheap.
    bloc.add(const SaleRecentMoreRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repo.pagesAsked, [0, 1]);
    await bloc.close();
  });

  test('offline, there is no page to fetch and the list stays', () async {
    final repo = PagingSaleRepository(120);
    final bloc = await loaded(repo);
    network.online = false;

    bloc.add(const SaleRecentMoreRequested());
    await bloc.stream.firstWhere((s) => s.recentHasMore == false);

    expect(bloc.state.recent, hasLength(50));
    expect(repo.pagesAsked, [0]);
    await bloc.close();
  });
}
