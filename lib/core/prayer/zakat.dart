/// Pure Zakat math: nisab thresholds and the 2.5% obligation.
///
/// The nisab (minimum wealth) is the monetary equivalent of 87.48 g of gold or
/// 612.36 g of silver. When both prices are known the lower threshold is used,
/// which is the more cautious (and more common) choice for the poor.
library;

import 'dart:math' as math;

/// Wealth to assess for Zakat. All amounts are in the same currency.
class ZakatInputs {
  const ZakatInputs({
    this.cash = 0,
    this.goldGrams = 0,
    this.goldPricePerGram = 0,
    this.silverGrams = 0,
    this.silverPricePerGram = 0,
    this.businessAssets = 0,
    this.investments = 0,
    this.liabilities = 0,
  });

  /// Nisab in grams of gold.
  static const double goldNisabGrams = 87.48;

  /// Nisab in grams of silver.
  static const double silverNisabGrams = 612.36;

  /// The Zakat rate: one fortieth, 2.5%.
  static const double rate = 0.025;

  final double cash;
  final double goldGrams;
  final double goldPricePerGram;
  final double silverGrams;
  final double silverPricePerGram;
  final double businessAssets;
  final double investments;
  final double liabilities;

  /// Monetary value of the gold held.
  double get goldValue => math.max(0, goldGrams) * math.max(0, goldPricePerGram);

  /// Monetary value of the silver held.
  double get silverValue => math.max(0, silverGrams) * math.max(0, silverPricePerGram);

  /// Everything owned, before debts.
  double get totalAssets =>
      math.max(0, cash) +
      goldValue +
      silverValue +
      math.max(0, businessAssets) +
      math.max(0, investments);

  /// Assets minus liabilities, never below zero.
  double get netAssets => math.max(0, totalAssets - math.max(0, liabilities));

  Map<String, double> get breakdown => <String, double>{
        'cash': math.max(0, cash),
        'gold': goldValue,
        'silver': silverValue,
        'business': math.max(0, businessAssets),
        'investments': math.max(0, investments),
        'liabilities': math.max(0, liabilities),
      };
}

/// The outcome of a Zakat assessment.
class ZakatResult {
  const ZakatResult({
    required this.netAssets,
    required this.goldNisabValue,
    required this.silverNisabValue,
    required this.nisabValue,
    required this.hasNisab,
    required this.due,
    required this.zakatAmount,
  });

  final double netAssets;

  /// Monetary nisab from the gold price (0 when no gold price was given).
  final double goldNisabValue;

  /// Monetary nisab from the silver price (0 when no silver price was given).
  final double silverNisabValue;

  /// The applicable nisab: the lower of the available thresholds.
  final double nisabValue;

  /// False when neither a gold nor a silver price was provided.
  final bool hasNisab;

  /// True when [netAssets] reached [nisabValue].
  final bool due;

  /// 2.5% of [netAssets] when [due], otherwise 0.
  final double zakatAmount;

  /// Progress towards the nisab, clamped to 0..1.
  double get progress {
    if (!hasNisab || nisabValue <= 0) return due ? 1 : 0;
    return (netAssets / nisabValue).clamp(0.0, 1.0);
  }
}

/// Assesses [inputs] and returns the nisab, whether Zakat is due and how much.
ZakatResult calculateZakat(ZakatInputs inputs) {
  final goldNisab = ZakatInputs.goldNisabGrams * math.max(0, inputs.goldPricePerGram);
  final silverNisab = ZakatInputs.silverNisabGrams * math.max(0, inputs.silverPricePerGram);
  final candidates = <double>[
    if (goldNisab > 0) goldNisab,
    if (silverNisab > 0) silverNisab,
  ];
  final hasNisab = candidates.isNotEmpty;
  final nisab = hasNisab ? candidates.reduce(math.min) : 0.0;
  final net = inputs.netAssets;
  final due = hasNisab && net >= nisab;
  return ZakatResult(
    netAssets: net,
    goldNisabValue: goldNisab,
    silverNisabValue: silverNisab,
    nisabValue: nisab,
    hasNisab: hasNisab,
    due: due,
    zakatAmount: due ? net * ZakatInputs.rate : 0,
  );
}
