import 'package:flutter/material.dart';
import 'package:flutter_pos/data/models/product_models.dart';
import 'package:flutter_pos/presentation/widgets/aduinola/sale_product_tile.dart';
import 'package:flutter_test/flutter_test.dart';

/// The grid gave photoless tiles a height derived from the column width, which
/// fits three desktop columns and crushes two phone ones. At 185x127 the price
/// was cut off under the add button. These are the sizes the grid actually
/// produces, and the tile has to survive the narrowest of them.
void main() {
  Product product(String name) => Product(
    id: 'p1',
    name: name,
    sellingPrice: 20000,
    stockQuantity: 4,
  );

  Future<void> pumpAt(WidgetTester tester, Size size, String name) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: size.width,
              height: size.height,
              child: SaleProductTile(
                product: product(name),
                quantity: 0,
                onAdd: () {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('a tile fits in the two columns of a phone', (tester) async {
    await pumpAt(tester, const Size(185, 172), 'Jamaa');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long name over two lines still fits', (tester) async {
    await pumpAt(tester, const Size(185, 172), 'Baby poty gari item 110');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tile fits in the three columns of a desktop', (tester) async {
    await pumpAt(tester, const Size(262, 172), 'Basin 053 munngetho');
    expect(tester.takeException(), isNull);
  });
}
