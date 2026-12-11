import 'package:flutter_pos/data/models/feed_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Buying from suppliers is not till work. A purchase cannot be opened,
/// received against or paid from the POS, so listing one here gave a cashier a
/// record they could neither act on nor read in full.
void main() {
  test('a till lists no purchases', () {
    expect(TxType.posTypes, isNot(contains(TxType.purchase)));
    expect(TxType.posTypes, isNot(contains(TxType.purchaseReturn)));
  });

  test('everything a till does do is still listed', () {
    expect(
      TxType.posTypes,
      containsAll({
        TxType.sale,
        TxType.saleReturn,
        TxType.quotation,
        TxType.paymentIn,
        TxType.paymentOut,
        TxType.expense,
        TxType.partyTransfer,
      }),
    );
  });

  test('the cashier subset is unchanged by this', () {
    expect(TxType.cashierTypes, {
      TxType.sale,
      TxType.saleReturn,
      TxType.quotation,
    });
  });
}
