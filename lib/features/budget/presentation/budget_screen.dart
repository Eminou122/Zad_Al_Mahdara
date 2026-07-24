import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/zad_tokens.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/zad_animated_entry.dart';
import '../../../core/widgets/zad_card.dart';
import '../../../core/widgets/zad_info_banner.dart';
import '../../../core/widgets/zad_scaffold.dart';
import '../../../core/widgets/zad_section_header.dart';
import '../../../core/widgets/zad_permanent_delete_confirm.dart';
import '../../../services/auth_service.dart';
import '../data/budget_cache_service.dart';
import '../data/budget_service.dart';
import '../domain/budget_models.dart';
import 'widgets/budget_quick_action_card.dart';
import 'widgets/budget_summary_card.dart';
import 'widgets/recurring_purchases_card.dart';
import 'widgets/spending_progress_card.dart';

class BudgetScreen extends StatefulWidget {
  final AuthService authService;
  final BudgetService? budgetService;

  const BudgetScreen({
    super.key,
    required this.authService,
    this.budgetService,
  });

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetCountBadge extends StatelessWidget {
  final String text;
  const _BudgetCountBadge(this.text);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: ZadTokens.primary.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(fontSize: 12)),
  );
}

class _BudgetScreenState extends State<BudgetScreen> {
  late final BudgetService _budget;
  late final BudgetCacheService _cacheService;
  BudgetOverview? _overview;
  List<TodayRecurringPurchase> _todayRecurring = [];
  List<RecurringPurchase> _recurringItems = [];
  RecurringPurchaseOverview? _recurringStats;
  RecurringPurchaseHistory _recurringHistory = const RecurringPurchaseHistory(
    items: [],
    summaries: {},
  );
  final Set<String> _selectedExpenseIds = {};
  final Set<String> _expandedGroups = {
    'today-purchases',
    'subscriptions',
    'recurring-purchases',
    'expenses',
  };
  final Set<String> _expandedDailyPurchaseIds = {};
  bool _expenseSelectionMode = false;
  bool _deletingExpenses = false;
  bool _isLoading = true;
  String? _error;
  bool _isOfflineCached = false;
  DateTime? _cachedAt;
  final Set<String> _updatingRecurring = {};
  final Set<String> _deactivatingSubscriptions = {};
  int _loadGeneration = 0;
  int _mutationGeneration = 0;
  int _recurringGeneration = 0;

  @override
  void initState() {
    super.initState();
    _budget = widget.budgetService ?? BudgetService(widget.authService);
    _cacheService = BudgetCacheService();
    _load();
  }

  Future<void> _load({bool? showLoading, bool throwOnError = false}) async {
    final loadGeneration = ++_loadGeneration;
    final mutationGeneration = _mutationGeneration;
    final isInitialLoad = showLoading ?? _overview == null;
    setState(() {
      if (isInitialLoad) _isLoading = true;
      _error = null;
    });
    try {
      final ov = await _budget.getOverview();
      final today = await _budget.getTodayRecurringPurchases();
      final recurringItems = await _budget.getRecurringPurchases();
      final recurringStats = await _budget.getRecurringPurchaseOverview();
      final recurringHistory = await _budget.getRecurringPurchaseHistory(
        limit: 100,
      );
      if (!mounted ||
          loadGeneration != _loadGeneration ||
          mutationGeneration != _mutationGeneration) {
        return;
      }
      final profileId = widget.authService.profile?.id;
      if (profileId != null) {
        await _cacheService.save(
          profileId,
          BudgetCachePayload(
            cachedAt: DateTime.now(),
            overview: ov,
            todayRecurring: today,
            recurringItems: recurringItems,
            recurringStats: recurringStats,
          ),
        );
      }
      if (!mounted ||
          loadGeneration != _loadGeneration ||
          mutationGeneration != _mutationGeneration) {
        return;
      }
      setState(() {
        _overview = ov;
        _todayRecurring = today;
        _recurringItems = recurringItems;
        _recurringStats = recurringStats;
        _recurringHistory = recurringHistory;
        _isLoading = false;
        _isOfflineCached = false;
        _cachedAt = null;
      });
    } catch (e) {
      if (!isInitialLoad) {
        if (throwOnError) rethrow;
        return;
      }
      final profileId = widget.authService.profile?.id;
      if (mounted && profileId != null) {
        final cached = await _cacheService.load(profileId);
        if (mounted && cached != null) {
          setState(() {
            _overview = cached.overview;
            _todayRecurring = cached.todayRecurring;
            _recurringItems = cached.recurringItems;
            _recurringStats = cached.recurringStats;
            _isLoading = false;
            _isOfflineCached = true;
            _cachedAt = cached.cachedAt;
          });
          return;
        }
      }
      if (mounted) {
        setState(() {
          _error = _arabicError(e);
          _isLoading = false;
        });
      }
      if (throwOnError) rethrow;
    }
  }

  void _applyBudgetOverview(BudgetOverview overview, int mutationVersion) {
    if (!mounted || mutationVersion != _mutationGeneration) return;
    ++_loadGeneration;
    setState(() {
      _overview = overview;
      _isLoading = false;
      _isOfflineCached = false;
      _cachedAt = null;
    });
  }

  Future<void> _refreshOverview(int mutationVersion) async {
    try {
      final overview = await _budget.getOverview();
      _applyBudgetOverview(overview, mutationVersion);
    } catch (e) {
      if (mounted && mutationVersion == _mutationGeneration) {
        _showError(_arabicError(e));
      }
    }
  }

  Future<void> _openOverviewRoute(String route, {Object? extra}) async {
    final mutationVersion = ++_mutationGeneration;
    final result = await context.push<Object?>(route, extra: extra);
    if (result is BudgetOverview) {
      _applyBudgetOverview(result, mutationVersion);
    }
  }

  void _onOfflineAction() {
    _showError('هذه العملية تحتاج إلى اتصال بالإنترنت');
  }

  Future<void> _markRecurring(
    TodayRecurringPurchase item,
    String status,
  ) async {
    if (_isOfflineCached) {
      _onOfflineAction();
      return;
    }
    final key = _occurrenceKey(item);
    if (_updatingRecurring.contains(key)) return;
    final mutationVersion = ++_mutationGeneration;
    final recurringVersion = ++_recurringGeneration;
    setState(() => _updatingRecurring.add(key));
    try {
      final updatedToday = await _budget.markRecurringPurchaseOccurrence(
        recurringPurchaseId: item.recurringPurchaseId,
        occurrenceDate: item.occurrenceDate,
        status: status,
      );
      if (!mounted ||
          mutationVersion != _mutationGeneration ||
          recurringVersion != _recurringGeneration) {
        return;
      }
      setState(() {
        _todayRecurring = updatedToday;
      });
      await Future.wait([
        _refreshOverview(mutationVersion),
        _refreshRecurringStats(recurringVersion),
      ]);
    } catch (_) {
      if (mounted && mutationVersion == _mutationGeneration) {
        _showError('تعذر حفظ التغيير. حاول مرة أخرى.');
      }
    } finally {
      if (mounted) setState(() => _updatingRecurring.remove(key));
    }
  }

  Future<void> _refreshRecurringStats(int recurringVersion) async {
    try {
      final stats = await _budget.getRecurringPurchaseOverview();
      if (mounted && recurringVersion == _recurringGeneration) {
        setState(() => _recurringStats = stats);
      }
    } catch (e) {
      if (mounted && recurringVersion == _recurringGeneration) {
        _showError(_arabicError(e));
      }
    }
  }

  Future<void> _openRecurring() async {
    final items = await context.push<List<RecurringPurchase>>(
      '/budget/recurring',
    );
    if (items is! List<RecurringPurchase> || !mounted) return;
    final recurringVersion = ++_recurringGeneration;
    setState(() => _recurringItems = items);
    await _refreshRecurringStats(recurringVersion);
  }

  String _occurrenceKey(TodayRecurringPurchase item) =>
      '${item.recurringPurchaseId}:${_dateKey(item.occurrenceDate)}';

  String _dateKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _deleteExpenses(List<String> ids) async {
    if (ids.isEmpty || _deletingExpenses) return;
    if (!await zadPermanentDeleteConfirm(context, count: ids.length)) return;
    setState(() => _deletingExpenses = true);
    try {
      final overview = await _budget.deleteExpenses(ids);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _selectedExpenseIds.clear();
        _expenseSelectionMode = false;
        _isOfflineCached = false;
        _cachedAt = null;
      });
    } catch (e) {
      if (mounted) _showError(_arabicError(e));
    } finally {
      if (mounted) setState(() => _deletingExpenses = false);
    }
  }

  Future<void> _deleteRecurringOccurrence(
    RecurringPurchaseHistoryItem occurrence,
  ) async {
    if (_deletingExpenses || _isOfflineCached) return;
    if (!await zadPermanentDeleteConfirm(context, count: 1)) return;
    setState(() => _deletingExpenses = true);
    try {
      final result = await _budget.deleteRecurringPurchaseOccurrences([
        occurrence.occurrenceId,
      ]);
      if (!mounted) return;
      setState(() {
        _overview = result.budgetOverview;
        _recurringHistory = result.history;
        _isOfflineCached = false;
        _cachedAt = null;
      });
    } catch (e) {
      if (mounted) _showError(_arabicError(e));
    } finally {
      if (mounted) setState(() => _deletingExpenses = false);
    }
  }

  Future<void> _deleteRecurringOccurrences(
    List<RecurringPurchaseHistoryItem> occurrences,
  ) async {
    if (occurrences.isEmpty || _deletingExpenses || _isOfflineCached) return;
    if (!await zadPermanentDeleteConfirm(context, count: occurrences.length)) return;
    setState(() => _deletingExpenses = true);
    try {
      final result = await _budget.deleteRecurringPurchaseOccurrences(
        occurrences.map((o) => o.occurrenceId).toList(),
      );
      if (!mounted) return;
      setState(() {
        _overview = result.budgetOverview;
        _recurringHistory = result.history;
        _selectedExpenseIds.clear();
      });
    } catch (e) {
      if (mounted) _showError(_arabicError(e));
    } finally {
      if (mounted) setState(() => _deletingExpenses = false);
    }
  }

  Future<void> _deleteRecurringPurchase(RecurringPurchase purchase) async {
    if (_deletingExpenses || _isOfflineCached) return;
    final confirmed = await zadPermanentDeleteConfirm(
      context,
      count: 1,
      title: 'حذف المشتريات اليومية نهائياً',
      body: 'سيتم حذف هذه المشتريات اليومية وجميع العمليات المرتبطة بها نهائياً، ولا يمكن استعادتها بعد ذلك. هل تريد المتابعة؟',
    );
    if (!confirmed) return;
    setState(() => _deletingExpenses = true);
    try {
      final overview = await _budget.deleteRecurringPurchases([purchase.id]);
      final remaining = _recurringItems.where((p) => p.id != purchase.id).toList();
      final stats = await _budget.getRecurringPurchaseOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _recurringItems = remaining;
        _recurringStats = stats;
        _recurringHistory = RecurringPurchaseHistory(
          items: _recurringHistory.items
              .where((o) => o.recurringPurchaseId != purchase.id)
              .toList(),
          summaries: Map.from(_recurringHistory.summaries)
            ..remove(purchase.id),
        );
        _expandedDailyPurchaseIds.remove(purchase.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم حذف المشتريات اليومية وجميع عملياتها نهائياً')),
      );
    } catch (e) {
      if (mounted) _showError(_arabicError(e));
    } finally {
      if (mounted) setState(() => _deletingExpenses = false);
    }
  }

  Future<void> _deleteSelectedExpenses() =>
      _deleteExpenses(_selectedExpenseIds.toList());

  void _toggleExpense(String id) => setState(
    () => _selectedExpenseIds.contains(id)
        ? _selectedExpenseIds.remove(id)
        : _selectedExpenseIds.add(id),
  );

  void _toggleGroup(String id) => setState(
    () => _expandedGroups.contains(id)
        ? _expandedGroups.remove(id)
        : _expandedGroups.add(id),
  );

  Widget _groupHeader({
    required String id,
    required String title,
    required IconData icon,
    required int count,
    String? latest,
    double? total,
  }) {
    final expanded = _expandedGroups.contains(id);
    return ZadCard(
      key: ValueKey('budget-group-$id-${expanded ? 'expanded' : 'collapsed'}'),
      margin: const EdgeInsets.only(bottom: ZadTokens.s2),
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        expanded: expanded,
        child: InkWell(
          onTap: () => _toggleGroup(id),
          borderRadius: BorderRadius.circular(ZadTokens.radiusMd),
          child: Padding(
            padding: const EdgeInsets.all(ZadTokens.s3),
            child: Row(
              children: [
                Icon(icon, color: ZadTokens.primary),
                const SizedBox(width: ZadTokens.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          _BudgetCountBadge('$count'),
                        ],
                      ),
                      if (latest != null) ...[
                        const SizedBox(height: ZadTokens.s1),
                        Text(
                          'آخر عملية: $latest',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: ZadTokens.textMuted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (total != null)
                        Text(
                          'الإجمالي: ${total.toStringAsFixed(2)} MRU',
                          style: const TextStyle(
                            color: ZadTokens.textMuted,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(expanded ? Icons.expand_less : Icons.expand_more),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deactivateSub(String id) async {
    if (_isOfflineCached) {
      _onOfflineAction();
      return;
    }
    if (_deactivatingSubscriptions.contains(id)) return;
    setState(() => _deactivatingSubscriptions.add(id));
    final ok = await _confirm(
      'إلغاء الاشتراك',
      'هل تريد إلغاء تفعيل هذا الاشتراك؟',
    );
    if (!ok) {
      if (mounted) setState(() => _deactivatingSubscriptions.remove(id));
      return;
    }
    try {
      await _budget.deactivateSubscription(id);
      await _refreshOverview(++_mutationGeneration);
    } catch (e) {
      if (mounted) _showError(_arabicError(e));
    } finally {
      if (mounted) setState(() => _deactivatingSubscriptions.remove(id));
    }
  }

  Future<bool> _confirm(String title, String body) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _goSetup() =>
      _openOverviewRoute('/budget/setup', extra: _overview?.budgetPlan);

  @override
  Widget build(BuildContext context) {
    return ZadScaffold(
      title: 'ميزانيتي',
      onRefresh: () => _load(showLoading: false, throwOnError: true),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null)
                  ZadInfoBanner(_error!, kind: ZadBannerKind.danger),
                if (_isOfflineCached)
                  ZadInfoBanner(
                    _cachedAt != null
                        ? 'أنت تشاهد آخر نسخة محفوظة\nآخر تحديث: ${_fmtDateTime(_cachedAt!)}'
                        : 'أنت تشاهد آخر نسخة محفوظة',
                    kind: ZadBannerKind.warning,
                  ),
                if (_overview != null) ..._body(_overview!),
              ],
            ),
    );
  }

  List<Widget> _body(BudgetOverview ov) {
    return [
      ZadAnimatedEntry(
        child: BudgetSummaryCard(
          plan: ov.budgetPlan,
          summary: ov.summary,
          onSetup: _goSetup,
        ),
      ),
      if (ov.budgetPlan != null && ov.summary != null) ...[
        const SizedBox(height: ZadTokens.s3),
        ZadAnimatedEntry(
          delay: const Duration(milliseconds: 60),
          child: SpendingProgressCard(
            plan: ov.budgetPlan!,
            summary: ov.summary!,
          ),
        ),
      ],
      const ZadSectionHeader('إجراءات سريعة'),
      // Row of 4 circular actions (Stitch); first one gold-filled.
      ZadAnimatedEntry(
        delay: const Duration(milliseconds: 120),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: BudgetQuickActionCard(
                icon: Icons.add_circle_outline,
                label: 'إضافة مصروف',
                filled: true,
                enabled: !_isOfflineCached,
                onTap: _isOfflineCached
                    ? _onOfflineAction
                    : () => _openOverviewRoute('/budget/expense/new'),
              ),
            ),
            Expanded(
              child: BudgetQuickActionCard(
                icon: Icons.tune_outlined,
                label: 'إعداد الميزانية',
                enabled: !_isOfflineCached,
                onTap: _isOfflineCached ? _onOfflineAction : _goSetup,
              ),
            ),
            Expanded(
              child: BudgetQuickActionCard(
                icon: Icons.autorenew_outlined,
                label: 'الاشتراكات',
                enabled: !_isOfflineCached,
                onTap: _isOfflineCached
                    ? _onOfflineAction
                    : () => _openOverviewRoute('/budget/subscription/new'),
              ),
            ),
            Expanded(
              child: BudgetQuickActionCard(
                icon: Icons.shopping_basket_outlined,
                label: 'المشتريات',
                enabled: !_isOfflineCached,
                onTap: _isOfflineCached ? _onOfflineAction : _openRecurring,
              ),
            ),
          ],
        ),
      ),
      _groupHeader(
        id: 'today-purchases',
        title: 'مشتريات اليوم',
        icon: Icons.shopping_basket_outlined,
        count: _todayRecurring.length,
        latest: _todayRecurring.isEmpty ? null : _todayRecurring.first.name,
        total: ov.summary?.todayRecurringExpectedTotal,
      ),
      if (_expandedGroups.contains('today-purchases') &&
          _todayRecurring.isEmpty)
        const ZadCard(
          child: Text(
            'لا توجد مشتريات متكررة اليوم',
            style: TextStyle(color: ZadTokens.textMuted),
          ),
        )
      else if (_expandedGroups.contains('today-purchases'))
        for (final item in _todayRecurring)
          Builder(
            builder: (context) {
              final isUpdating = _updatingRecurring.contains(
                _occurrenceKey(item),
              );
              return ZadCard(
                margin: const EdgeInsets.only(bottom: ZadTokens.s2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        // Status-tinted icon tile (Stitch: green = purchased,
                        // gold = pending, muted = skipped).
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _statusColor(
                              item.status,
                            ).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.shopping_basket_outlined,
                            size: 22,
                            color: _statusColor(item.status),
                          ),
                        ),
                        const SizedBox(width: ZadTokens.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_statusText(item.status)}'
                                '${item.reminderTime == null ? '' : '  •  تذكير: ${formatArabicTime12(item.reminderTime)}'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _statusColor(item.status),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${item.price.toStringAsFixed(2)} MRU',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: ZadTokens.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: ZadTokens.s2),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: _chipStyle,
                            onPressed: item.status == 'purchased' || isUpdating
                                ? null
                                : () => _markRecurring(item, 'purchased'),
                            child: isUpdating
                                ? const SizedBox(
                                    height: 16,
                                    width: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('تم الشراء'),
                          ),
                        ),
                        const SizedBox(width: ZadTokens.s2),
                        Expanded(
                          child: OutlinedButton(
                            style: _chipStyle,
                            onPressed: item.status == 'skipped' || isUpdating
                                ? null
                                : () => _markRecurring(item, 'skipped'),
                            child: const Text('لم أشترِ'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      if (ov.activeSubscriptions.isNotEmpty) ...[
        _groupHeader(
          id: 'subscriptions',
          title: 'الاشتراكات الفعالة',
          icon: Icons.autorenew_outlined,
          count: ov.activeSubscriptions.length,
          latest: ov.activeSubscriptions.first.name,
          total: ov.summary?.subscriptionTotal,
        ),
        if (_expandedGroups.contains('subscriptions'))
          for (final sub in ov.activeSubscriptions)
            ZadCard(
              margin: const EdgeInsets.only(bottom: ZadTokens.s2),
              padding: const EdgeInsets.symmetric(
                horizontal: ZadTokens.s4,
                vertical: ZadTokens.s3,
              ),
              child: Row(
                children: [
                  // Gold-tinted tile (Stitch: amber = planned commitment).
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ZadTokens.gold.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.autorenew_outlined,
                      color: ZadTokens.goldDark,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: ZadTokens.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sub.name,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${_fmtDate(sub.startDate)} ← ${_fmtDate(sub.endDate)}'
                          '  •  تذكير بالتجديد قبل ${sub.notifyDaysBefore} أيام لتفادي انقطاع الخدمة',
                          style: const TextStyle(
                            fontSize: 12,
                            color: ZadTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${sub.amount.toStringAsFixed(2)} MRU',
                    // Amber: planned commitment, not an actual expense.
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: ZadTokens.warning,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: 'تعديل',
                    onPressed: _deactivatingSubscriptions.contains(sub.id)
                        ? null
                        : () => _openOverviewRoute(
                            '/budget/subscription/new',
                            extra: sub,
                          ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 20,
                      color: ZadTokens.danger,
                    ),
                    tooltip: 'إلغاء',
                    onPressed: _deactivatingSubscriptions.contains(sub.id)
                        ? null
                        : () => _deactivateSub(sub.id),
                  ),
                ],
              ),
            ),
      ],
      _groupHeader(
        id: 'recurring-purchases',
        title: 'المشتريات اليومية',
        icon: Icons.shopping_basket_outlined,
        count: _recurringItems.length,
        latest: _recurringItems.isEmpty ? null : _recurringItems.first.name,
        total: _recurringStats?.plannedTotal,
      ),
      if (_expandedGroups.contains('recurring-purchases'))
        RecurringPurchasesCard(
          items: _recurringItems,
          history: _recurringHistory,
          expandedIds: _expandedDailyPurchaseIds,
          onToggle: (id) => setState(
            () => _expandedDailyPurchaseIds.contains(id)
                ? _expandedDailyPurchaseIds.remove(id)
                : _expandedDailyPurchaseIds.add(id),
          ),
          onDelete: _deleteRecurringOccurrence,
          onDeleteSelected: _deleteRecurringOccurrences,
          onDeletePurchase: _deleteRecurringPurchase,
          onManage: _openRecurring,
        ),
      if (ov.recentExpenses
          .where((expense) => expense.source == 'manual')
          .isNotEmpty) ...[
        _groupHeader(
          id: 'expenses',
          title: 'آخر المصروفات',
          icon: Icons.receipt_long_outlined,
          count: ov.recentExpenses
              .where((expense) => expense.source == 'manual')
              .length,
          latest: ov.recentExpenses
              .firstWhere((expense) => expense.source == 'manual')
              .itemName,
          total: ov.summary?.totalSpent,
        ),
        if (_expandedGroups.contains('expenses'))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: ZadTokens.s2,
              runSpacing: ZadTokens.s1,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!_expenseSelectionMode)
                  TextButton(
                    onPressed: () =>
                        setState(() => _expenseSelectionMode = true),
                    child: const Text('تحديد'),
                  )
                else ...[
                  TextButton(
                    onPressed: () => setState(
                      () => _selectedExpenseIds.addAll(
                        ov.recentExpenses
                            .where((e) => e.source == 'manual')
                            .map((e) => e.id),
                      ),
                    ),
                    child: const Text('تحديد الكل'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _selectedExpenseIds.clear();
                      _expenseSelectionMode = false;
                    }),
                    child: const Text('إلغاء التحديد'),
                  ),
                  if (_selectedExpenseIds.isNotEmpty) ...[
                    Text('تم تحديد ${_selectedExpenseIds.length}'),
                    TextButton(
                      onPressed: _deletingExpenses
                          ? null
                          : _deleteSelectedExpenses,
                      child: const Text('حذف المحدد'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        if (_expandedGroups.contains('expenses'))
          for (final exp in ov.recentExpenses.where(
            (expense) => expense.source == 'manual',
          ))
            ZadCard(
              margin: const EdgeInsets.only(bottom: ZadTokens.s2),
              padding: const EdgeInsets.symmetric(
                horizontal: ZadTokens.s4,
                vertical: ZadTokens.s3,
              ),
              child: Row(
                children: [
                  // Neutral circular icon tile (Stitch expense rows).
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: ZadTokens.surfaceContainer,
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      size: 20,
                      color: ZadTokens.textMuted,
                    ),
                  ),
                  const SizedBox(width: ZadTokens.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exp.itemName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _fmtDate(exp.expenseDate) +
                              (exp.category != null
                                  ? '  •  ${exp.category}'
                                  : ''),
                          style: const TextStyle(
                            fontSize: 12,
                            color: ZadTokens.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '- ${exp.amount.toStringAsFixed(2)}',
                    // Red: money already spent (Stitch "- 150.00" style).
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: ZadTokens.danger,
                    ),
                  ),
                  if (_expenseSelectionMode && exp.source == 'manual')
                    Checkbox(
                      value: _selectedExpenseIds.contains(exp.id),
                      onChanged: (_) => _toggleExpense(exp.id),
                    )
                  else if (exp.source == 'manual')
                    IconButton(
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      tooltip: 'تعديل',
                      onPressed: () =>
                          _openOverviewRoute('/budget/expense/new', extra: exp),
                    ),
                  if (exp.source == 'manual')
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 20,
                        color: ZadTokens.danger,
                      ),
                      tooltip: 'حذف نهائياً',
                      onPressed: _deletingExpenses
                          ? null
                          : () => _deleteExpenses([exp.id]),
                    ),
                ],
              ),
            ),
      ],
    ];
  }

  static final _chipStyle = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 36)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: ZadTokens.s4),
    ),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
    ),
  );

  static String _fmtDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String _fmtDateTime(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String _statusText(String status) {
    if (status == 'purchased') {
      return 'تم الشراء';
    }
    if (status == 'skipped') {
      return 'لم يتم الشراء';
    }
    return 'لم يحدد بعد';
  }

  // purchased = green, skipped = neutral, pending = amber.
  static Color _statusColor(String status) {
    if (status == 'purchased') return ZadTokens.primary;
    if (status == 'skipped') return ZadTokens.textMuted;
    return ZadTokens.warning;
  }

  static String _arabicError(Object e) {
    final msg = e.toString().toLowerCase();
    if (msg.contains('invalid session')) {
      return 'انتهت جلستك — يرجى إعادة تسجيل الدخول';
    }
    if (msg.contains('expense_date outside')) {
      return 'التاريخ خارج نطاق الميزانية';
    }
    if (msg.contains('not found') || msg.contains('not deletable')) {
      return 'العنصر غير موجود';
    }
    if (e is PostgrestException) return 'خطأ: ${e.message}';
    return 'حدث خطأ — تحقق من اتصالك بالإنترنت';
  }
}
