import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zad_al_mahdara/features/budget/domain/budget_models.dart';
import 'package:zad_al_mahdara/features/budget/presentation/widgets/recurring_purchases_card.dart';

void main() {
  final purchase = RecurringPurchase(
    id: 'milk',
    name: 'Milk',
    price: 25,
    frequency: 'daily',
    startDate: DateTime(2026, 7, 1),
    endDate: DateTime(2026, 7, 30),
    isActive: true,
  );
  final occurrence = RecurringPurchaseHistoryItem(
    occurrenceId: 'occ-1',
    recurringPurchaseId: 'milk',
    name: 'Milk',
    price: 25,
    occurrenceDate: DateTime(2026, 7, 24),
    status: 'purchased',
    isVoided: false,
    definitionRemoved: false,
  );
  final history = RecurringPurchaseHistory(
    items: [occurrence],
    summaries: {
      'milk': RecurringPurchaseHistorySummary(
        completedCount: 3,
        completedTotal: 75,
        latestPurchaseDate: DateTime(2026, 7, 24),
      ),
    },
  );

  Widget host(Widget child) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  );

  testWidgets('shows authoritative purchase summary and expands history', (
    tester,
  ) async {
    final expanded = <String>{};
    await tester.pumpWidget(
      host(
        RecurringPurchasesCard(
          items: [purchase],
          history: history,
          expandedIds: expanded,
          onToggle: expanded.add,
          onDelete: (_) {},
          onManage: () {},
        ),
      ),
    );
    expect(find.text('3 عملية مكتملة  •  2026-07-24'), findsOneWidget);
    expect(find.text('الإجمالي: 75.00 MRU'), findsOneWidget);
    expect(find.textContaining('2026-07-24 — 25.00 MRU'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('daily-purchase-toggle-milk')));
    expect(expanded, {'milk'});
  });

  testWidgets('wraps long names at 320px', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      host(
        RecurringPurchasesCard(
          items: [purchase],
          history: history,
          expandedIds: const {'milk'},
          onToggle: (_) {},
          onDelete: (_) {},
          onManage: () {},
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
