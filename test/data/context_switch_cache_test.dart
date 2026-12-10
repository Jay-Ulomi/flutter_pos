import 'package:drift/drift.dart' show Value;
import 'package:flutter_pos/data/datasources/local/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_database.dart';

/// Switching business or branch used to swap the ids and stop there. Nothing on
/// the device is scoped by business — the cached tables have no business column
/// — so the previous shop's catalogue stayed, and offline that is what the till
/// priced and sold against.
void main() {
  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  Future<void> seedOneBusinessWorthOfCache() async {
    await db.upsertProduct(
      CachedProductsCompanion.insert(
        id: 'p-azam',
        name: 'Azam ice cream 1L',
        sellingPrice: 6500,
        cachedAt: DateTime(2026, 12, 10),
      ),
    );
    await db.upsertCategory(
      CachedCategoriesCompanion.insert(
        id: 'c-frozen',
        name: 'Frozen',
        cachedAt: DateTime(2026, 12, 10),
      ),
    );
    await db.upsertCustomer(
      CachedCustomersCompanion.insert(
        id: 'cu-amina',
        name: 'Amina Juma',
        cachedAt: DateTime(2026, 12, 10),
      ),
    );
    await db.cacheSession('s-1', '{"id":"s-1"}');
    await db.setMeta('last_delta_at', '2026-12-10T08:00:00Z');
  }

  test('a context switch takes the cached catalogue with it', () async {
    await seedOneBusinessWorthOfCache();
    expect(await db.getAllProducts(), isNotEmpty);

    await db.clearContextCache();

    // Nothing of the previous business is left to price a sale with.
    expect(await db.getAllProducts(), isEmpty);
    expect(await db.getAllCategories(), isEmpty);
    expect(await db.getAllCustomers(), isEmpty);
    expect(await db.getCachedSession('s-1'), isNull);
    // A stale cursor would make the next delta skip what the new branch needs.
    expect(await db.getMeta('last_delta_at'), isNull);
  });

  test('it keeps the sales the server has not accepted yet', () async {
    await seedOneBusinessWorthOfCache();
    await db.insertPendingSale(
      PendingSalesCompanion.insert(
        localId: 'local-1',
        clientId: const Value('client-1'),
        saleJson: '{"totalAmount":13000}',
        createdAt: DateTime(2026, 12, 10, 18, 42),
      ),
    );

    await db.clearContextCache();

    // This is money, and it belongs to the till that rang it up. The backend
    // refuses a queued sale whose session belongs to another branch, so it has
    // to go up from the original context rather than be discarded here.
    final pending = await db.getPendingSales();
    expect(pending, hasLength(1));
    expect(pending.single.localId, 'local-1');
    expect(await db.pendingWorkCount(), 1);
  });
}
