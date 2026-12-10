import 'package:drift/drift.dart' show Value;
import 'package:flutter_pos/data/datasources/local/database.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_database.dart';

/// A sale the server has refused is not a sale that failed to send. The queue
/// must tell them apart, or it spends eight months resending something that
/// cannot be accepted.
void main() {
  late AppDatabase db;

  PendingSalesCompanion row(String id, String status, {int retries = 0}) {
    return PendingSalesCompanion.insert(
      localId: id,
      saleJson: '{"totalAmount":6083}',
      createdAt: DateTime.now(),
      status: Value(status),
      retryCount: Value(retries),
    );
  }

  setUp(() async => db = await openTestDatabase());
  tearDown(() => db.close());

  test('a refused sale is never sent again', () async {
    await db.insertPendingSale(row('waiting', 'pending'));
    await db.insertPendingSale(row('missed', 'failed'));
    await db.insertPendingSale(row('refused', 'rejected'));

    final queue = (await db.getPendingSales()).map((s) => s.localId).toSet();

    expect(queue, {'waiting', 'missed'});
    expect(queue.contains('refused'), isFalse);
  });

  test('a refused sale still shows as needing attention', () async {
    await db.insertPendingSale(row('missed', 'failed'));
    await db.insertPendingSale(row('refused', 'rejected'));

    // Both count: one is still being tried, one is waiting for a person.
    // Neither has quietly gone away.
    expect(await db.getFailedSaleCount(), 2);
    expect(await db.getRejectedSaleCount(), 1);
  });

  test('discarding takes the refused and leaves what may yet land', () async {
    await db.insertPendingSale(row('missed', 'failed'));
    await db.insertPendingSale(row('refused', 'rejected'));

    expect(await db.deleteFailedSales(), 1);

    final left = (await db.getAllSalesRows()).map((s) => s.localId).toList();
    expect(left, ['missed']);
  });
}
