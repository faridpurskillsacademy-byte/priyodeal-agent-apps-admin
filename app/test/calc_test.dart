import 'package:flutter_test/flutter_test.dart';
import 'package:priyodeal_partner/services/calc.dart';

void main() {
  group('subtotal / discount / VAT / total', () {
    test('subtotal sums price*qty, ignores negative lines', () {
      expect(
        Calc.subtotal([
          (price: 100, qty: 2),
          (price: 50, qty: 3),
          (price: -10, qty: 5),
        ]),
        350,
      );
      expect(Calc.subtotal([]), 0);
    });

    test('flat discount capped at subtotal', () {
      expect(
        Calc.discountTaka(subtotal: 500, value: 100, isPercent: false),
        100,
      );
      expect(
        Calc.discountTaka(subtotal: 500, value: 900, isPercent: false),
        500,
      );
      expect(Calc.discountTaka(subtotal: 500, value: -50, isPercent: false), 0);
    });

    test('percent discount capped at 100%', () {
      expect(Calc.discountTaka(subtotal: 500, value: 10, isPercent: true), 50);
      expect(
        Calc.discountTaka(subtotal: 500, value: 150, isPercent: true),
        500,
      );
    });

    test('VAT on discounted amount', () {
      expect(Calc.vatAmount(subtotal: 1000, discount: 100, vatPercent: 5), 45);
      expect(Calc.vatAmount(subtotal: 100, discount: 200, vatPercent: 5), 0);
    });

    test('grand total floor 0 with delivery + VAT', () {
      expect(
        Calc.grandTotal(subtotal: 1000, discount: 100, vat: 45, delivery: 60),
        1005,
      );
      expect(Calc.grandTotal(subtotal: 100, discount: 500), 0);
    });
  });

  group('due / change', () {
    test('partial payment leaves due, no change', () {
      expect(Calc.due(total: 1000, paid: 400), 600);
      expect(Calc.change(total: 1000, paid: 400), 0);
      expect(Calc.keptPaid(total: 1000, paid: 400), 400);
    });

    test('overpayment is change, not negative due; kept = total', () {
      expect(Calc.due(total: 1000, paid: 1200), 0);
      expect(Calc.change(total: 1000, paid: 1200), 200);
      expect(Calc.keptPaid(total: 1000, paid: 1200), 1000);
    });

    test('exact and zero payment', () {
      expect(Calc.due(total: 500, paid: 500), 0);
      expect(Calc.due(total: 500, paid: 0), 500);
    });
  });

  group('cashbook balance', () {
    test('opening + in - out', () {
      expect(
        Calc.cashBalance(opening: 1000, ins: [500, 200], outs: [300]),
        1400,
      );
    });

    test('overdraft stays negative (not clamped to 0)', () {
      expect(Calc.cashBalance(ins: [100], outs: [500]), -400);
    });

    test('cash closing diff surplus/shortage with drawings', () {
      expect(
        Calc.cashClosingDiff(expected: 5000, counted: 4500, drawings: 500),
        0,
      );
      expect(Calc.cashClosingDiff(expected: 5000, counted: 4800), -200);
      expect(Calc.cashClosingDiff(expected: 5000, counted: 5200), 200);
    });
  });

  group('profit', () {
    test('gross and net profit, loss negative', () {
      expect(Calc.grossProfit(revenue: 10000, costOfGoods: 7000), 3000);
      expect(
        Calc.netProfit(revenue: 10000, costOfGoods: 7000, expenses: 1000),
        2000,
      );
      expect(
        Calc.netProfit(revenue: 10000, costOfGoods: 7000, expenses: 4000),
        -1000,
      );
    });

    test('margin percent, zero buy price safe', () {
      expect(Calc.marginPercent(buy: 100, sell: 125), 25);
      expect(Calc.marginPercent(buy: 0, sell: 125), 0);
    });
  });

  group('stock', () {
    test('stock after sale, oversell visible + canSell', () {
      expect(Calc.stockAfterSale(stock: 10, qty: 3), 7);
      expect(Calc.stockAfterSale(stock: 2, qty: 5), -3);
      expect(Calc.canSell(stock: 2, qty: 5), isFalse);
      expect(Calc.canSell(stock: 5, qty: 5), isTrue);
      expect(Calc.canSell(stock: 5, qty: 0), isFalse);
    });

    test('stock value ignores negative stock', () {
      expect(
        Calc.stockValue([(stock: 10, price: 100), (stock: -5, price: 100)]),
        1000,
      );
    });

    test('weighted buy price on restock', () {
      expect(
        Calc.weightedBuyPrice(
          oldStock: 10,
          oldBuy: 100,
          newQty: 10,
          newBuy: 120,
        ),
        110,
      );
      expect(
        Calc.weightedBuyPrice(oldStock: 0, oldBuy: 0, newQty: 5, newBuy: 80),
        80,
      );
    });
  });

  group('dena-pawna due payment', () {
    test('partial payment reduces due', () {
      final r = Calc.applyDuePayment(dueAmount: 2000, paid: 500);
      expect(r.newDue, 1500);
      expect(r.excess, 0);
    });

    test('overpayment capped, excess reported, sign never flips', () {
      final r = Calc.applyDuePayment(dueAmount: 2000, paid: 2500);
      expect(r.newDue, 0);
      expect(r.excess, 500);
    });

    test('purchase due floor 0', () {
      expect(Calc.purchaseDue(total: 5000, paid: 2000), 3000);
      expect(Calc.purchaseDue(total: 5000, paid: 6000), 0);
    });
  });
}
