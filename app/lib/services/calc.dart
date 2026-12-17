/// Pure money/stock calculations. No I/O, no state — unit-tested in
/// test/calc_test.dart. All amounts are taka (double); negative or
/// non-finite inputs are treated as 0 unless a function says otherwise.
class Calc {
  static double _nn(double v) => (v.isFinite && v > 0) ? v : 0;

  /// Sum of price*qty lines. Negative price/qty lines contribute 0.
  static double subtotal(Iterable<({double price, double qty})> lines) =>
      lines.fold(0.0, (s, l) => s + _nn(l.price) * _nn(l.qty));

  /// Discount in taka, capped at [subtotal] (never makes total negative).
  /// [isPercent]: value is 0-100 percent, also capped at 100.
  static double discountTaka({
    required double subtotal,
    required double value,
    required bool isPercent,
  }) {
    final base = _nn(subtotal);
    if (base == 0) return 0;
    final raw = isPercent ? base * _nn(value).clamp(0, 100) / 100 : _nn(value);
    return raw.clamp(0.0, base);
  }

  /// VAT on the discounted amount: (subtotal - discount) * rate%.
  static double vatAmount({
    required double subtotal,
    double discount = 0,
    required double vatPercent,
  }) {
    final taxable = (_nn(subtotal) - _nn(discount)).clamp(0.0, double.infinity);
    return taxable * _nn(vatPercent) / 100;
  }

  /// Grand total = subtotal - discount(cap) + VAT + delivery, floor 0.
  static double grandTotal({
    required double subtotal,
    double discount = 0,
    double vat = 0,
    double delivery = 0,
  }) {
    final d = discountTaka(
      subtotal: subtotal,
      value: discount,
      isPercent: false,
    );
    return (_nn(subtotal) - d + _nn(vat) + _nn(delivery)).clamp(
      0.0,
      double.infinity,
    );
  }

  /// Amount still owed. Overpayment is NOT negative due (see [change]).
  static double due({required double total, required double paid}) =>
      (_nn(total) - _nn(paid)).clamp(0.0, double.infinity);

  /// Cash to hand back when paid > total.
  static double change({required double total, required double paid}) =>
      (_nn(paid) - _nn(total)).clamp(0.0, double.infinity);

  /// Money actually kept by the shop from a payment (paid minus change).
  static double keptPaid({required double total, required double paid}) =>
      _nn(paid) - change(total: total, paid: paid);

  /// Cashbook balance = opening + in - out. May go negative (real
  /// overdraft must stay visible, never clamped to 0).
  static double cashBalance({
    double opening = 0,
    required Iterable<double> ins,
    required Iterable<double> outs,
  }) =>
      opening +
      ins.fold(0.0, (s, v) => s + _nn(v)) -
      outs.fold(0.0, (s, v) => s + _nn(v));

  /// Gross profit of a sale: revenue (after discount) - cost of goods.
  static double grossProfit({
    required double revenue,
    required double costOfGoods,
  }) => _nn(revenue) - _nn(costOfGoods);

  /// Net profit = gross profit - expenses. Can be negative (loss).
  static double netProfit({
    required double revenue,
    required double costOfGoods,
    required double expenses,
  }) => grossProfit(revenue: revenue, costOfGoods: costOfGoods) - _nn(expenses);

  /// Margin % on buy price; 0 when buy price is 0 (no divide-by-zero).
  static double marginPercent({required double buy, required double sell}) =>
      buy <= 0 ? 0 : (sell - buy) / buy * 100;

  /// Stock after a sale; oversell is reported, not hidden: result may be
  /// negative so callers can block/warn instead of silently clamping to 0.
  static double stockAfterSale({required double stock, required double qty}) =>
      stock - _nn(qty);

  static bool canSell({required double stock, required double qty}) =>
      qty > 0 && qty <= stock;

  /// Stock value at cost / at sell price (negative stock counts as 0).
  static double stockValue(Iterable<({double stock, double price})> items) =>
      items.fold(0.0, (s, i) => s + _nn(i.stock) * _nn(i.price));

  /// Due after a payment, capped so overpayment cannot flip the sign
  /// (customer due must not become shop payable and vice versa).
  /// Returns (newDue, excess) where excess is the overpaid amount.
  static ({double newDue, double excess}) applyDuePayment({
    required double dueAmount,
    required double paid,
  }) {
    final d = _nn(dueAmount);
    final p = _nn(paid);
    return (
      newDue: (d - p).clamp(0.0, double.infinity),
      excess: (p - d).clamp(0.0, double.infinity),
    );
  }

  /// Purchase due = total - paid, floor 0; overpay reported via [change].
  static double purchaseDue({required double total, required double paid}) =>
      due(total: total, paid: paid);

  /// Weighted-average buy price after restocking (keeps profit honest
  /// instead of overwriting buy price with the latest cost).
  static double weightedBuyPrice({
    required double oldStock,
    required double oldBuy,
    required double newQty,
    required double newBuy,
  }) {
    final totalQty = _nn(oldStock) + _nn(newQty);
    if (totalQty == 0) return _nn(newBuy);
    return (_nn(oldStock) * _nn(oldBuy) + _nn(newQty) * _nn(newBuy)) / totalQty;
  }

  /// Cash closing difference: counted + drawings - expected.
  /// Positive = surplus, negative = shortage.
  static double cashClosingDiff({
    required double expected,
    required double counted,
    double drawings = 0,
  }) => _nn(counted) + _nn(drawings) - expected;
}
