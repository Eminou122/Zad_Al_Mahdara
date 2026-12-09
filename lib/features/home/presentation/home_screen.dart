import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/refresh/app_refresh_coordinator.dart';
import '../../../core/theme/zad_tokens.dart';
import '../../../core/widgets/zad_confirm.dart';
import '../../../core/widgets/zad_messaging_badge_scope.dart';
import '../../../core/widgets/zad_notification_badge_scope.dart';
import '../../../core/widgets/zad_scaffold.dart';
import '../../../core/widgets/zad_section_header.dart';
import '../../../services/auth_service.dart';
import '../../budget/data/budget_service.dart';
import '../../budget/domain/budget_models.dart';
import '../../teams/data/team_service.dart';
import '../../teams/data/team_turn_service.dart';
import '../../teams/domain/team_models.dart';
import '../../teams/domain/team_turn_models.dart';

/// Home "today" board: today's turn per team, budget snapshot, today's
/// unmarked purchases, and unread counts. Read-only — every action opens
/// the screen that owns it, so turn/purchase workflows live in one place.
class HomeScreen extends StatefulWidget {
  final AuthService authService;
  final TeamService? teamService;
  final TeamTurnService? turnService;
  final BudgetService? budgetService;

  const HomeScreen({
    super.key,
    required this.authService,
    this.teamService,
    this.turnService,
    this.budgetService,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _TeamToday {
  final TeamSummary team;
  final TeamTurnState? state; // null: this team's turn state failed to load
  const _TeamToday(this.team, this.state);
}

class _HomeScreenState extends State<HomeScreen> {
  late final _teams = widget.teamService ?? TeamService(widget.authService);
  late final _turns = widget.turnService ?? TeamTurnService(widget.authService);
  late final _budget =
      widget.budgetService ?? BudgetService(widget.authService);

  List<_TeamToday>? _teamsToday;
  bool _teamsFailed = false;
  BudgetOverview? _overview;
  bool _budgetFailed = false;
  List<TodayRecurringPurchase> _purchases = const [];
  late final VoidCallback _unsubscribeRoute;

  @override
  void initState() {
    super.initState();
    _load();
    // Home is kept alive by the swipe shell, so reload when it is shown again.
    _unsubscribeRoute = AppRefreshCoordinator.instance
        .subscribeRootRouteVisible((route) {
          if (route == '/home') _load();
        });
  }

  @override
  void dispose() {
    _unsubscribeRoute();
    super.dispose();
  }

  Future<void> _load() => Future.wait([_loadTeams(), _loadBudget()]);

  Future<void> _loadTeams() async {
    try {
      final teams = await _teams.getMyTeams();
      // ponytail: one get_team_turn_state call per team (N+1); add a batched
      // RPC if members start joining many teams.
      final states = await Future.wait(teams.map((t) => _stateOrNull(t.id)));
      if (!mounted) return;
      setState(() {
        _teamsToday = [
          for (var i = 0; i < teams.length; i++)
            _TeamToday(teams[i], states[i]),
        ];
        _teamsFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _teamsFailed = true);
    }
  }

  Future<TeamTurnState?> _stateOrNull(String teamId) async {
    try {
      return await _turns.getTurnState(teamId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadBudget() async {
    try {
      final overview = await _budget.getOverview();
      if (mounted) {
        setState(() {
          _overview = overview;
          _budgetFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _budgetFailed = true);
    }
    try {
      final purchases = await _budget.getTodayRecurringPurchases();
      if (mounted) setState(() => _purchases = purchases);
    } catch (_) {
      // Optional section: stays hidden when it cannot load.
    }
  }

  void _open(String route) => context.push(route).then((_) => _load());

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.authService,
      builder: (context, _) {
        if (widget.authService.isLoadingSession) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final name = widget.authService.displayName;
        return ZadScaffold(
          title: 'الرئيسية',
          onRefresh: _load,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                name.isNotEmpty ? 'مرحباً، $name' : 'مرحباً بك',
                style: Theme.of(context).textTheme.titleLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const ZadSectionHeader('دور اليوم'),
              ..._turnSection(),
              const ZadSectionHeader('الميزانية'),
              _budgetSection(),
              ..._purchasesSection(),
              ..._attentionSection(context),
              const SizedBox(height: ZadTokens.s5),
              OutlinedButton.icon(
                icon: const Icon(Icons.settings_outlined, size: 20),
                label: const Text('إعدادات الحساب'),
                onPressed: () => context.push('/account'),
              ),
              const SizedBox(height: ZadTokens.s2),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: ZadTokens.danger,
                  side: const BorderSide(color: ZadTokens.danger),
                ),
                icon: const Icon(Icons.logout, size: 20),
                label: const Text('تسجيل الخروج'),
                onPressed: () async {
                  final ok = await zadConfirm(
                    context,
                    title: 'تأكيد الخروج',
                    body: 'هل تريد الخروج من التطبيق؟',
                    confirmLabel: 'خروج',
                  );
                  if (ok) widget.authService.logout();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _turnSection() {
    if (_teamsFailed) {
      return [_ErrorRow(message: 'تعذر تحميل الفرق', onRetry: _load)];
    }
    final teams = _teamsToday;
    if (teams == null) return const [_Loading()];
    if (teams.isEmpty) {
      return [
        _Card(
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'لست في أي فريق بعد. تصفح الفرق المتاحة واطلب الانضمام.',
                  style: TextStyle(fontSize: 13.5),
                ),
              ),
              TextButton(
                onPressed: () => _open('/directory'),
                child: const Text('الفرق المتاحة'),
              ),
            ],
          ),
        ),
      ];
    }
    return [
      for (final (i, t) in teams.indexed) ...[
        if (i > 0) const SizedBox(height: ZadTokens.s3),
        _TurnCard(item: t, onOpen: () => _open('/teams/${t.team.id}')),
      ],
    ];
  }

  Widget _budgetSection() {
    if (_budgetFailed) {
      return _ErrorRow(message: 'تعذر تحميل الميزانية', onRetry: _load);
    }
    final overview = _overview;
    if (overview == null) return const _Loading();
    final plan = overview.budgetPlan;
    final s = overview.summary;
    if (plan == null || s == null) {
      return _Card(
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'لم تُعدّ ميزانية بعد.',
                style: TextStyle(fontSize: 13.5),
              ),
            ),
            TextButton(
              onPressed: () => _open('/budget/setup'),
              child: const Text('إعداد الميزانية'),
            ),
          ],
        ),
      );
    }
    final spent = plan.totalMoney <= 0
        ? 0.0
        : ((plan.totalMoney - s.remainingMoney) / plan.totalMoney)
              .clamp(0.0, 1.0)
              .toDouble();
    return _Card(
      onTap: () => context.go('/budget'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  formatMru(s.remainingMoney),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: ZadTokens.primaryDark,
                  ),
                ),
              ),
              const SizedBox(width: ZadTokens.s2),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'متبقٍ من ${formatMru(plan.totalMoney)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ZadTokens.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadTokens.s3),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: spent,
              minHeight: 8,
              backgroundColor: ZadTokens.surfaceContainer,
              color: ZadTokens.primary,
              semanticsLabel: 'نسبة المصروف من الميزانية',
            ),
          ),
          const SizedBox(height: ZadTokens.s3),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: 'مصروف اليوم',
                  value: formatMru(s.todaySpending),
                  danger: s.isOverDailyLimit,
                ),
              ),
              const SizedBox(width: ZadTokens.s2),
              Expanded(
                child: _Stat(
                  label: 'الحد اليومي الآمن',
                  value: formatMru(s.safeDailyLimit),
                ),
              ),
            ],
          ),
          if (s.isOverDailyLimit) ...[
            const SizedBox(height: ZadTokens.s2),
            Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 18,
                  color: ZadTokens.danger,
                ),
                const SizedBox(width: ZadTokens.s1 + 2),
                Expanded(
                  child: Text(
                    'تجاوزت الحد اليومي بـ ${formatMru(s.todaySpending - s.safeDailyLimit)}',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ZadTokens.danger,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _purchasesSection() {
    final pending = _purchases
        .where((p) => p.status == 'unmarked' && !p.isVoided)
        .toList();
    if (pending.isEmpty) return const [];
    return [
      ZadSectionHeader(
        'مشتريات اليوم',
        trailing: TextButton(
          onPressed: () => _open('/budget/recurring'),
          child: const Text('إدارة'),
        ),
      ),
      _Card(
        child: Column(
          children: [
            for (final (i, p) in pending.indexed) ...[
              if (i > 0) const Divider(height: ZadTokens.s4),
              Row(
                children: [
                  const Icon(
                    Icons.shopping_basket_outlined,
                    color: ZadTokens.goldDark,
                  ),
                  const SizedBox(width: ZadTokens.s3),
                  Expanded(
                    child: Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    formatMru(p.price),
                    style: const TextStyle(color: ZadTokens.textMuted),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _attentionSection(BuildContext context) {
    final notifications =
        ZadNotificationBadgeScope.maybeOf(context)?.unreadCount ?? 0;
    final messages =
        ZadMessagingBadgeScope.maybeOf(context)?.totalUnreadCount ?? 0;
    if (notifications == 0 && messages == 0) return const [];
    return [
      const ZadSectionHeader('يحتاج انتباهك'),
      _Card(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            if (notifications > 0)
              _CountRow(
                icon: Icons.notifications_outlined,
                label: 'تنبيهات غير مقروءة',
                count: notifications,
                onTap: () => context.go('/notifications'),
              ),
            if (messages > 0)
              _CountRow(
                icon: Icons.mail_outline,
                label: 'رسائل غير مقروءة',
                count: messages,
                onTap: () => context.go('/messages'),
              ),
          ],
        ),
      ),
    ];
  }
}

/// Whole-number MRU with thousands separators: 2300.4 → "MRU 2,300".
String formatMru(double value) {
  final n = value.round();
  final digits = n.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return 'MRU ${n < 0 ? '-' : ''}$buf';
}

class _TurnCard extends StatelessWidget {
  final _TeamToday item;
  final VoidCallback onOpen;
  const _TurnCard({required this.item, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final team = item.team;
    final state = item.state;
    final today = state?.todayTurn;
    final next = state?.nextMember;
    final (String caption, String headline) = switch ((state, today)) {
      (null, _) => ('تعذر تحميل حالة الدور', team.name),
      (_, final t?) => ('المسؤول اليوم', t.displayName),
      _ when next != null => (
        'لم يبدأ دور اليوم بعد',
        'التالي: ${next.displayName}',
      ),
      _ => ('لم يبدأ دور اليوم بعد', 'لا يوجد أعضاء نشطون'),
    };
    final detail = today == null
        ? null
        : [
            switch (today.status) {
              'completed' => 'تم إكمال الدور',
              'skipped' => 'تم التخطي',
              _ when today.memberCompletedAt != null => 'بانتظار تأكيد القائد',
              _ => 'بانتظار العضو',
            },
            if (next != null) 'التالي: ${next.displayName}',
          ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(ZadTokens.s4),
      decoration: BoxDecoration(
        color: ZadTokens.primaryDark,
        borderRadius: BorderRadius.circular(ZadTokens.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  team.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: ZadTokens.gold,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  teamTypeLabels[team.teamType] ?? team.teamType,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ZadTokens.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZadTokens.s3),
          Text(
            caption,
            style: const TextStyle(fontSize: 13, color: Colors.white70),
          ),
          Text(
            headline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          if (detail != null)
            Text(
              detail,
              style: const TextStyle(fontSize: 13, color: ZadTokens.goldSoft),
            ),
          const SizedBox(height: ZadTokens.s3),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ZadTokens.gold,
              foregroundColor: ZadTokens.text,
              minimumSize: const Size(double.infinity, 44),
            ),
            onPressed: onOpen,
            child: const Text('فتح الفريق'),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  const _Card({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(ZadTokens.s4),
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ZadTokens.radiusMd),
      side: const BorderSide(color: Color(0xFFF2E0CC)),
    );
    return Material(
      color: ZadTokens.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final bool danger;
  const _Stat({required this.label, required this.value, this.danger = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(ZadTokens.s2 + 2),
      decoration: BoxDecoration(
        color: ZadTokens.background,
        borderRadius: BorderRadius.circular(ZadTokens.radiusSm + 4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: ZadTokens.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: danger ? ZadTokens.danger : ZadTokens.text,
            ),
          ),
        ],
      ),
    );
  }
}

class _CountRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback onTap;
  const _CountRow({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ZadTokens.s4),
          child: Row(
            children: [
              Icon(icon, color: ZadTokens.primary),
              const SizedBox(width: ZadTokens.s3),
              Expanded(child: Text(label)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: ZadTokens.danger,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorRow extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorRow({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return _Card(
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: ZadTokens.textMuted),
          const SizedBox(width: ZadTokens.s3),
          Expanded(child: Text(message)),
          TextButton(onPressed: onRetry, child: const Text('إعادة المحاولة')),
        ],
      ),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(ZadTokens.s4),
    child: Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
    ),
  );
}
