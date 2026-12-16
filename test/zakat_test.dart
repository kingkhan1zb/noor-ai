import 'package:flutter_test/flutter_test.dart';
import 'package:noor_ai/core/prayer/zakat.dart';

void main() {
  const goldPrice = 200.0;
  final goldNisab = ZakatInputs.goldNisabGrams * goldPrice;

  group('Zakat · nisab threshold', () {
    test('below nisab: nothing is due', () {
      final result = calculateZakat(const ZakatInputs(cash: 10000, goldPricePerGram: goldPrice));
      expect(result.hasNisab, isTrue);
      expect(result.nisabValue, closeTo(goldNisab, 1e-9));
      expect(result.due, isFalse);
      expect(result.zakatAmount, 0);
      expect(result.progress, closeTo(10000 / goldNisab, 1e-9));
    });

    test('exactly at nisab: zakat is due on the whole amount', () {
      final result = calculateZakat(ZakatInputs(cash: goldNisab, goldPricePerGram: goldPrice));
      expect(result.due, isTrue);
      expect(result.progress, 1);
      expect(result.zakatAmount, closeTo(goldNisab * ZakatInputs.rate, 1e-9));
    });

    test('above nisab: 2.5% of the net assets', () {
      final result = calculateZakat(const ZakatInputs(cash: 40000, goldPricePerGram: goldPrice));
      expect(result.due, isTrue);
      expect(result.zakatAmount, closeTo(1000, 1e-9));
    });
  });

  group('Zakat · liabilities and assets', () {
    test('liabilities reduce the net assets and can cancel the zakat', () {
      final result = calculateZakat(
        const ZakatInputs(cash: 30000, liabilities: 15000, goldPricePerGram: goldPrice),
      );
      expect(result.netAssets, closeTo(15000, 1e-9));
      expect(result.due, isFalse);
      expect(result.zakatAmount, 0);
    });

    test('liabilities never push net assets below zero', () {
      final result = calculateZakat(
        const ZakatInputs(cash: 5000, liabilities: 9000, goldPricePerGram: goldPrice),
      );
      expect(result.netAssets, 0);
      expect(result.due, isFalse);
      expect(result.zakatAmount, 0);
    });

    test('gold and silver holdings are valued at their price per gram', () {
      final result = calculateZakat(
        ZakatInputs(goldGrams: ZakatInputs.goldNisabGrams, goldPricePerGram: goldPrice),
      );
      expect(result.netAssets, closeTo(goldNisab, 1e-9));
      expect(result.due, isTrue);
      expect(result.zakatAmount, closeTo(goldNisab * ZakatInputs.rate, 1e-9));
    });

    test('business assets and investments are part of the wealth', () {
      final result = calculateZakat(
        const ZakatInputs(businessAssets: 10000, investments: 5000, goldPricePerGram: goldPrice),
      );
      expect(result.netAssets, 15000);
      expect(result.due, isFalse);
    });
  });

  group('Zakat · choosing the nisab', () {
    test('the lower silver nisab wins when both prices are known', () {
      final result = calculateZakat(
        const ZakatInputs(cash: 2000, goldPricePerGram: goldPrice, silverPricePerGram: 2),
      );
      final silverNisab = ZakatInputs.silverNisabGrams * 2;
      expect(result.goldNisabValue, closeTo(goldNisab, 1e-9));
      expect(result.silverNisabValue, closeTo(silverNisab, 1e-9));
      expect(result.nisabValue, closeTo(silverNisab, 1e-9));
      expect(result.due, isTrue);
      expect(result.zakatAmount, closeTo(50, 1e-9));
    });

    test('without a gold or silver price there is no nisab to compare with', () {
      final result = calculateZakat(const ZakatInputs(cash: 100000));
      expect(result.hasNisab, isFalse);
      expect(result.nisabValue, 0);
      expect(result.due, isFalse);
      expect(result.zakatAmount, 0);
      expect(result.progress, 0);
    });

    test('a gold-only nisab is used when silver has no price', () {
      final result = calculateZakat(
        const ZakatInputs(cash: 20000, goldPricePerGram: goldPrice, silverGrams: 100),
      );
      expect(result.nisabValue, closeTo(goldNisab, 1e-9));
      expect(result.due, isTrue);
      expect(result.zakatAmount, closeTo(500, 1e-9));
    });
  });
}
