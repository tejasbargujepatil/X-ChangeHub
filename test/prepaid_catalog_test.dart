import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:xchangehub/services/prepaid.dart';

void main() {
  test('Only a single exact India plan can open checkout', () {
    ProductDetails item({
      String id = 'premium_30_days',
      double amount = 299,
      String currency = 'INR',
    }) => ProductDetails(
      id: id,
      title: 'Premium',
      description: '30 days',
      price: '₹299',
      rawPrice: amount,
      currencyCode: currency,
    );
    final correct = item();
    expect(Prepaid.verifiedPlan([correct]), same(correct));
    for (final invalid in <List<ProductDetails>>[
      [],
      [correct, correct],
      [item(id: 'other')],
      [item(amount: 300)],
      [item(currency: 'USD')],
    ]) {
      expect(Prepaid.verifiedPlan(invalid), isNull);
    }
  });
}
