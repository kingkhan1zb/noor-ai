import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/worship_strings.dart';
import '../../../core/prayer/zakat.dart';
import '../../../core/theme/app_theme.dart';
import '../../widgets/noor_ornaments.dart';

/// Zakat calculator: assets and deductions with a live nisab result.
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final TextEditingController _currency = TextEditingController(text: 'PKR');
  final TextEditingController _cash = TextEditingController();
  final TextEditingController _goldGrams = TextEditingController();
  final TextEditingController _goldPrice = TextEditingController();
  final TextEditingController _silverGrams = TextEditingController();
  final TextEditingController _silverPrice = TextEditingController();
  final TextEditingController _business = TextEditingController();
  final TextEditingController _investments = TextEditingController();
  final TextEditingController _liabilities = TextEditingController();

  List<TextEditingController> get _controllers => <TextEditingController>[
        _cash,
        _goldGrams,
        _goldPrice,
        _silverGrams,
        _silverPrice,
        _business,
        _investments,
        _liabilities,
      ];

  @override
  void dispose() {
    _currency.dispose();
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  double _parse(TextEditingController controller) =>
      double.tryParse(controller.text.replaceAll(',', '').trim()) ?? 0;

  bool _isInvalid(TextEditingController controller) {
    final text = controller.text.trim();
    if (text.isEmpty) return false;
    final value = double.tryParse(text.replaceAll(',', ''));
    return value == null || value < 0;
  }

  ZakatInputs get _inputs => ZakatInputs(
        cash: _parse(_cash),
        goldGrams: _parse(_goldGrams),
        goldPricePerGram: _parse(_goldPrice),
        silverGrams: _parse(_silverGrams),
        silverPricePerGram: _parse(_silverPrice),
        businessAssets: _parse(_business),
        investments: _parse(_investments),
        liabilities: _parse(_liabilities),
      );

  String get _currencyLabel => _currency.text.trim();

  /// Groups thousands and keeps two decimals: `1,234,567.89`.
  String _money(double value) {
    final fixed = value.abs().toStringAsFixed(2);
    final parts = fixed.split('.');
    final digits = parts[0];
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
      buffer.write(digits[i]);
    }
    return '${value < 0 ? '-' : ''}$buffer.${parts[1]}';
  }

  String _amount(double value) =>
      _currencyLabel.isEmpty ? _money(value) : '$_currencyLabel ${_money(value)}';

  Future<void> _copyBreakdown(ZakatResult result) async {
    final inputs = _inputs;
    final breakdown = inputs.breakdown;
    final lines = <String>[
      context.worship('worship.zakat.breakdownTitle'),
      '${context.worship('worship.zakat.currency')}: $_currencyLabel',
      '${context.worship('worship.zakat.cash')}: ${_amount(breakdown['cash']!)}',
      '${context.worship('worship.zakat.goldValue')}: ${_amount(breakdown['gold']!)}',
      '${context.worship('worship.zakat.silverValue')}: ${_amount(breakdown['silver']!)}',
      '${context.worship('worship.zakat.business')}: ${_amount(breakdown['business']!)}',
      '${context.worship('worship.zakat.investments')}: ${_amount(breakdown['investments']!)}',
      '${context.worship('worship.zakat.liabilities')}: ${_amount(breakdown['liabilities']!)}',
      '${context.worship('worship.zakat.netAssets')}: ${_amount(result.netAssets)}',
      '${context.worship('worship.zakat.nisab')}: '
          '${result.hasNisab ? _amount(result.nisabValue) : '—'}',
      context.worship(
        'worship.zakat.zakatLine',
        <String, String>{'amount': _amount(result.zakatAmount)},
      ),
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.worship('worship.zakat.copied'))));
  }

  Widget _field(TextEditingController controller, String label, IconData icon) {
    final invalid = _isInvalid(controller);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(
          labelText: label,
          errorText: invalid ? context.worship('worship.zakat.invalid') : null,
          prefixIcon: Icon(icon, size: 20),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = calculateZakat(_inputs);

    return Scaffold(
      appBar: AppBar(title: Text(context.worship('worship.zakat.title'))),
      body: NoorPage(
        scrollable: true,
        maxWidth: 680,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.worship('worship.zakat.subtitle'), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            _ResultCard(
              result: result,
              amount: _amount,
              onCopy: () => _copyBreakdown(result),
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  TextField(
                    controller: _currency,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: context.worship('worship.zakat.currency'),
                      prefixIcon: const Icon(Icons.payments_outlined, size: 20),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 16),
                  SectionHeader(title: context.worship('worship.zakat.assets')),
                  const SizedBox(height: 10),
                  _field(_cash, context.worship('worship.zakat.cash'), Icons.account_balance_wallet_outlined),
                  _field(_goldGrams, context.worship('worship.zakat.goldGrams'), Icons.diamond_outlined),
                  _field(_goldPrice, context.worship('worship.zakat.goldPrice'), Icons.sell_outlined),
                  _field(_silverGrams, context.worship('worship.zakat.silverGrams'), Icons.toll_outlined),
                  _field(_silverPrice, context.worship('worship.zakat.silverPrice'), Icons.sell_outlined),
                  _field(_business, context.worship('worship.zakat.business'), Icons.storefront_outlined),
                  _field(_investments, context.worship('worship.zakat.investments'), Icons.trending_up_rounded),
                  const SizedBox(height: 4),
                  SectionHeader(title: context.worship('worship.zakat.deductions')),
                  const SizedBox(height: 10),
                  _field(_liabilities, context.worship('worship.zakat.liabilities'), Icons.receipt_long_outlined),
                  Text(
                    context.worship('worship.zakat.nisabHint'),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Center(
              child: Text(
                context.worship('worship.zakat.disclaimer'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.amount, required this.onCopy});

  final ZakatResult result;
  final String Function(double value) amount;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final noor = NoorTheme.of(context);
    final due = result.due;
    final hasNisab = result.hasNisab;
    final percent = (result.progress * 100).round();

    return SoftCard(
      gradient: due
          ? LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: noor.heroGradient,
            )
          : null,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (due ? noor.gold : theme.colorScheme.primaryContainer)
                      .withValues(alpha: due ? 0.18 : (noor.isDark ? 0.5 : 0.8)),
                ),
                child: Icon(
                  due ? Icons.volunteer_activism_rounded : Icons.savings_outlined,
                  size: 21,
                  color: due ? noor.goldInk : (noor.isDark ? noor.accent : NoorColors.emeraldDeep),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(context.worship('worship.zakat.result'), style: theme.textTheme.titleMedium),
                    Text(
                      due
                          ? context.worship('worship.zakat.due')
                          : context.worship('worship.zakat.notDue'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: due ? noor.goldInk : null,
                        fontWeight: due ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.worship('worship.zakat.copy'),
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            amount(due ? result.zakatAmount : 0),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFamily: NoorFonts.heading,
              fontWeight: FontWeight.w700,
              color: due ? noor.goldInk : theme.colorScheme.onSurface,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          if (!hasNisab)
            Text(context.worship('worship.zakat.needPrices'), style: theme.textTheme.bodySmall)
          else if (!due)
            Text(context.worship('worship.zakat.belowNisab'), style: theme.textTheme.bodySmall),
          if (hasNisab) ...<Widget>[
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    context.worship('worship.zakat.progress', <String, String>{'percent': '$percent'}),
                    style: theme.textTheme.labelSmall,
                  ),
                ),
                Text(amount(result.nisabValue), style: theme.textTheme.labelSmall),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(NoorRadii.pill),
              child: LinearProgressIndicator(value: result.progress, minHeight: 8),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: <Widget>[
              _Metric(
                label: context.worship('worship.zakat.netAssets'),
                value: amount(result.netAssets),
              ),
              if (hasNisab)
                _Metric(
                  label: context.worship('worship.zakat.nisab'),
                  value: amount(result.nisabValue),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: theme.textTheme.bodySmall),
        const SizedBox(width: 5),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
