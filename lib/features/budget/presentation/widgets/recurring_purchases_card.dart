import 'package:flutter/material.dart';

import '../../../../core/theme/zad_tokens.dart';
import '../../../../core/widgets/zad_card.dart';
import '../../../../core/widgets/zad_badge.dart';
import '../../domain/budget_models.dart';

class RecurringPurchasesCard extends StatefulWidget {
  final List<RecurringPurchase> items;
  final RecurringPurchaseHistory history;
  final Set<String> expandedIds;
  final ValueChanged<String> onToggle;
  final ValueChanged<RecurringPurchaseHistoryItem> onDelete;
  final Future<void> Function(List<RecurringPurchaseHistoryItem>)
  onDeleteSelected;
  final ValueChanged<RecurringPurchase> onDeletePurchase;
  final VoidCallback onManage;

  const RecurringPurchasesCard({
    super.key,
    required this.items,
    required this.history,
    required this.expandedIds,
    required this.onToggle,
    required this.onDelete,
    required this.onDeleteSelected,
    required this.onDeletePurchase,
    required this.onManage,
  });

  @override
  State<RecurringPurchasesCard> createState() => _RecurringPurchasesCardState();
}

class _RecurringPurchasesCardState extends State<RecurringPurchasesCard> {
  final Map<String, Set<String>> _selected = {};
  final Set<String> _selectionModes = {};

  @override
  void didUpdateWidget(covariant RecurringPurchasesCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final available = widget.history.items.map((o) => o.occurrenceId).toSet();
    for (final id in _selected.keys.toList()) {
      _selected[id]!.removeWhere(
        (occurrenceId) => !available.contains(occurrenceId),
      );
      if (_selected[id]!.isEmpty &&
          !widget.items.any((purchase) => purchase.id == id)) {
        _selected.remove(id);
        _selectionModes.remove(id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) {
      return ZadCard(
        child: Column(
          children: [
            const Text('لا توجد مشتريات يومية متكررة بعد'),
            const SizedBox(height: ZadTokens.s3),
            ElevatedButton(
              onPressed: widget.onManage,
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
    final summary = widget.history.summaries[item.id];
    final expanded = widget.expandedIds.contains(item.id);
    final occurrences = widget.history.items
        .where((occurrence) => occurrence.recurringPurchaseId == item.id)
        .toList();
    final selected = _selected[item.id] ?? <String>{};
    final selectionMode = _selectionModes.contains(item.id);
    return ZadCard(
      key: ValueKey('daily-purchase-${item.id}'),
      margin: const EdgeInsets.only(bottom: ZadTokens.s2),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: ValueKey('daily-purchase-toggle-${item.id}'),
            onTap: () => widget.onToggle(item.id),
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
                  PopupMenuButton<String>(
                    tooltip: 'حذف المشتريات اليومية نهائياً',
                    onSelected: (_) => widget.onDeletePurchase(item),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('حذف المشتريات اليومية نهائياً'),
                      ),
                    ],
                  ),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: ZadTokens.s3,
                end: ZadTokens.s2,
                bottom: ZadTokens.s1,
              ),
              child: selectionMode
                  ? Wrap(
                      spacing: ZadTokens.s1,
                      runSpacing: ZadTokens.s1,
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            _selected[item.id] = occurrences
                                .map((o) => o.occurrenceId)
                                .toSet();
                          }),
                          child: const Text('تحديد الكل'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _selected[item.id]?.clear();
                          }),
                          child: const Text('إلغاء التحديد'),
                        ),
                        Text('تم تحديد ${selected.length}'),
                        TextButton(
                          onPressed: selected.isEmpty
                              ? null
                              : () => widget.onDeleteSelected(
                                  occurrences
                                      .where(
                                        (o) =>
                                            selected.contains(o.occurrenceId),
                                      )
                                      .toList(),
                                ),
                          child: const Text('حذف المحدد'),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            _selectionModes.remove(item.id);
                            _selected.remove(item.id);
                          }),
                          child: const Text('إلغاء'),
                        ),
                      ],
                    )
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _selectionModes.add(item.id);
                          _selected[item.id] = {};
                        }),
                        child: const Text('تحديد'),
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
                child: Material(
                  color:
                      selectionMode &&
                          selected.contains(occurrence.occurrenceId)
                      ? ZadTokens.primary.withValues(alpha: 0.10)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(ZadTokens.radiusSm),
                  child: InkWell(
                    onTap: selectionMode
                        ? () => setState(() {
                            final ids = _selected.putIfAbsent(
                              item.id,
                              () => {},
                            );
                            ids.contains(occurrence.occurrenceId)
                                ? ids.remove(occurrence.occurrenceId)
                                : ids.add(occurrence.occurrenceId);
                          })
                        : null,
                    borderRadius: BorderRadius.circular(ZadTokens.radiusSm),
                    child: Row(
                      children: [
                        if (selectionMode)
                          Checkbox(
                            value: selected.contains(occurrence.occurrenceId),
                            onChanged: (value) => setState(() {
                              final ids = _selected.putIfAbsent(
                                item.id,
                                () => {},
                              );
                              value == true
                                  ? ids.add(occurrence.occurrenceId)
                                  : ids.remove(occurrence.occurrenceId);
                            }),
                          ),
                        Expanded(
                          child: Text(
                            '${_date(occurrence.occurrenceDate)} — ${occurrence.price.toStringAsFixed(2)} MRU${occurrence.status == 'purchased' ? '' : '  •  ${_status(occurrence)}'}${occurrence.isVoided ? '  •  ملغى' : ''}',
                            softWrap: true,
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف نهائياً',
                          onPressed: selectionMode
                              ? null
                              : () => widget.onDelete(occurrence),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: ZadTokens.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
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
