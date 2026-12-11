import 'package:flutter/material.dart';
import 'package:flutter_pos/data/models/feed_models.dart';
import 'package:flutter_pos/presentation/screens/transactions/transactions_screen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eight of the nine kinds in the feed have no screen of their own, so tapping
/// one used to ripple and do nothing. They now show what the feed knows.
void main() {
  Future<void> pumpRow(WidgetTester tester, TransactionItem item) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: TransactionTile(item: item))),
    );
  }

  TransactionItem item(String type, {String? number}) => TransactionItem(
    type: type,
    id: 'tx-1',
    number: number,
    date: DateTime(2026, 4, 21, 12, 32),
    partyName: 'One Kariakoo',
    amount: 20403060,
    status: 'PAID',
    paymentMethod: 'BANK_TRANSFER',
  );

  testWidgets('a payment shows what the feed knows', (tester) async {
    await pumpRow(tester, item('PAYMENT_OUT', number: 'PO-000007'));
    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();

    expect(find.text('One Kariakoo'), findsWidgets);
    expect(find.text('BANK_TRANSFER'), findsOneWidget);
    // And it says what it cannot show, rather than looking incomplete.
    expect(find.textContaining('not kept with this record yet'), findsOneWidget);
  });

  testWidgets('an expense opens the same way', (tester) async {
    await pumpRow(tester, item('EXPENSE'));
    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();

    expect(find.text('Paid out'), findsOneWidget);
  });
}
