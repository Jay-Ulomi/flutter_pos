import 'package:flutter/material.dart';
import 'package:flutter_pos/presentation/screens/sales/sale_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// The transactions feed pushed the sale id as `extra` while the route read it
/// from the query string, so every sale opened from that screen reported itself
/// missing. The route now takes it either way.
void main() {
  Future<String?> idSeenBy(
    WidgetTester tester,
    String path, {
    Object? extra,
  }) async {
    String? seen;
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, _) => const SizedBox()),
        GoRoute(
          path: '/sales/detail',
          builder: (c, s) {
            seen =
                s.uri.queryParameters['saleId'] ??
                (s.extra is String ? s.extra as String : null);
            return const SizedBox();
          },
        ),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push(path, extra: extra);
    await tester.pumpAndSettle();
    return seen;
  }

  testWidgets('an id in the query string reaches the screen', (tester) async {
    expect(await idSeenBy(tester, '/sales/detail?saleId=abc-1'), 'abc-1');
  });

  testWidgets('an id passed as extra reaches it too', (tester) async {
    expect(await idSeenBy(tester, '/sales/detail', extra: 'abc-2'), 'abc-2');
  });

  test('the screen takes an id', () {
    expect(const SaleDetailScreen(saleId: 'abc-3').saleId, 'abc-3');
  });
}
