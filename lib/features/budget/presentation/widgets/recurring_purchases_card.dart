import 'package:flutter/material.dart';

import '../../../../core/theme/zad_tokens.dart';
import '../../../../core/widgets/zad_card.dart';
import '../../../../core/widgets/zad_badge.dart';
import '../../domain/budget_models.dart';

class RecurringPurchasesCard extends StatelessWidget {
  final List<RecurringPurchase> items;
  final RecurringPurchaseHistory history;
  final Set<String> expandedIds;
  final ValueChanged<String> onToggle;
  final ValueChanged<RecurringPurchaseHistoryItem> onDelete;
  final VoidCallback onManage;

  const RecurringPurchasesCard({
    super.key,
    required this.items,
    required this.history,
    required this.expandedIds,
    required this.onToggle,
    required this.onDelete,
    required this.onManage,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ZadCard(
        child: Column(
          children: [
            const Text('لا توجد مشتريات يومية متكررة بعد'),
            const SizedBox(height: ZadTokens.s3),
            ElevatedButton(
              onPressed: onManage,
              child: const Text('إدارة المشتريات المتكررة'),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (final item in items) _purchase(item)],
    );
  }

  Widget _purchase(RecurringPurchase item) {
    final summary = history.summaries[item.id];
    final expanded = expandedIds.contains(item.id);
    final occurrences = history.items
        .where((occurrence) => occurrence.recurringPurchaseId == item.id)
        .toList();
    return ZadCard(
      key: ValueKey('daily-purchase-${item.id}'),
      margin: const EdgeInsets.only(bottom: ZadTokens.s2),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('daily-purchase-toggle-${item.id}'),
            onTap: () => onToggle(item.id),
            borderRadius: BorderRadius.circular(ZadTokens.radiusMd),
            child: Padding(
              padding: const EdgeInsets.all(ZadTokens.s3),
              child: Row(
                children: [
                  const Icon(
                    Icons.shopping_basket_outlined,
                    color: ZadTokens.goldDark,
                  ),
                  const SizedBox(width: ZadTokens.s2),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${summary?.completedCount ?? 0} عملية مكتملة'
                          '${summary?.latestPurchaseDate == null ? '' : '  •  ${_date(summary!.latestPurchaseDate!)}'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ZadTokens.textMuted,
                          ),
                        ),
                        Text(
                          'الإجمالي: ${(summary?.completedTotal ?? 0).toStringAsFixed(2)} MRU',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ZadTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ZadBadge('${summary?.completedCount ?? 0}'),
                  const SizedBox(width: ZadTokens.s2),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (expanded)
            for (final occurrence in occurrences)
              Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: ZadTokens.s4,
                  end: ZadTokens.s2,
                  bottom: ZadTokens.s2,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_date(occurrence.occurrenceDate)} — ${occurrence.price.toStringAsFixed(2)} MRU${occurrence.status == 'purchased' ? '' : '  •  ${_status(occurrence)}'}${occurrence.isVoided ? '  •  ملغى' : ''}',
                        softWrap: true,
                      ),
                    ),
                    IconButton(
                      tooltip: 'حذف نهائياً',
                      onPressed: () => onDelete(occurrence),
                      icon: const Icon(
                        Icons.delete_outline,
                        color: ZadTokens.danger,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _status(RecurringPurchaseHistoryItem item) =>
      item.status == 'skipped' ? 'تم التخطي' : 'تم الشراء';
}
