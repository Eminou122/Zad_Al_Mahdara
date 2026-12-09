import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:zad_al_mahdara/features/budget/data/budget_service.dart';
import 'package:zad_al_mahdara/features/budget/domain/budget_models.dart';
import 'package:zad_al_mahdara/features/home/presentation/home_screen.dart';
import 'package:zad_al_mahdara/features/teams/data/team_service.dart';
import 'package:zad_al_mahdara/features/teams/data/team_turn_service.dart';
import 'package:zad_al_mahdara/features/teams/domain/team_models.dart';
import 'package:zad_al_mahdara/features/teams/domain/team_turn_models.dart';
import 'package:zad_al_mahdara/services/auth_service.dart';

class _Auth extends AuthService {
  @override
  bool get isLoadingSession => false;

  @override
  bool get isAuthenticated => true;

  @override
  String get displayName => 'أحمد';

  @override
  String? get currentToken => 'token-1';
}

class _Teams extends TeamService {
  final List<TeamSummary> teams;
  _Teams(this.teams) : super(AuthService());

  @override
  Future<List<TeamSummary>> getMyTeams() async => teams;
}

class _Turns extends TeamTurnService {
  final Map<String, TeamTurnState> states;
  _Turns(this.states) : super(AuthService());

  @override
  Future<TeamTurnState> getTurnState(String teamId) async =>
      states[teamId] ?? (throw Exception('no state'));
}

class _Budget extends BudgetService {
  final BudgetOverview? overview; // null: getOverview fails
  final List<TodayRecurringPurchase> purchases;
  _Budget(this.overview, [this.purchases = const []]) : super(AuthService());

  @override
  Future<BudgetOverview> getOverview() async =>
      overview ?? (throw Exception('offline'));

  @override
  Future<List<TodayRecurringPurchase>> getTodayRecurringPurchases() async =>
      purchases;
}

final _lunch = TeamSummary(
  id: 't1',
  name: 'فريق الغداء',
  teamType: 'lunch',
  isPublic: true,
  status: 'open',
  leaderName: 'أحمد',
  memberCount: 3,
  activeMemberCount: 3,
  inactiveMemberCount: 0,
);

TeamTurnState _state({Map<String, dynamic>? today, String? next}) =>
    TeamTurnState.fromJson({
      'can_manage_turns': true,
      'today_turn': today,
      'next_member': next == null
          ? null
          : {'member_id': 'm3', 'position': 3, 'display_name': next},
      'history': <dynamic>[],
    });

BudgetOverview _overview({bool withPlan = true}) => BudgetOverview.fromJson({
  'budget_plan': withPlan
      ? {
          'id': 'p1',
          'total_money': 3000,
          'start_date': '2026-11-29',
          'end_date': '2026-12-29',
          'note': null,
          'is_active': true,
        }
      : null,
  'summary': withPlan
      ? {
          'days_total': 31,
          'days_remaining': 21,
          'total_spent': 400,
          'subscription_total': 300,
          'remaining_money': 2300,
          'safe_daily_limit': 109.52,
          'today_spending': 120,
          'is_over_daily_limit': true,
        }
      : null,
  'active_subscriptions': <dynamic>[],
  'recent_expenses': <dynamic>[],
});

TodayRecurringPurchase _purchase(String name, String status) =>
    TodayRecurringPurchase(
      recurringPurchaseId: name,
      name: name,
      price: 25,
      frequency: 'daily',
      occurrenceDate: DateTime(2026, 12, 9),
      status: status,
    );

Widget _wrap({
  List<TeamSummary> teams = const [],
  Map<String, TeamTurnState> states = const {},
  BudgetOverview? overview,
  List<TodayRecurringPurchase> purchases = const [],
}) {
  final auth = _Auth();
  Widget stub(String text) => Scaffold(body: Text(text));
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (_, _) => HomeScreen(
          authService: auth,
          teamService: _Teams(teams),
          turnService: _Turns(states),
          budgetService: _Budget(overview, purchases),
        ),
      ),
      GoRoute(path: '/directory', builder: (_, _) => stub('directory route')),
      GoRoute(path: '/account', builder: (_, _) => stub('account route')),
      GoRoute(path: '/budget', builder: (_, _) => stub('budget route')),
      GoRoute(path: '/budget/setup', builder: (_, _) => stub('setup route')),
      GoRoute(
        path: '/teams/:id',
        builder: (_, s) => stub('team route ${s.pathParameters['id']}'),
      ),
    ],
  );
  return MaterialApp.router(routerConfig: router);
}

void main() {
  test('formatMru rounds and groups thousands', () {
    expect(formatMru(2300.4), 'MRU 2,300');
    expect(formatMru(1234567), 'MRU 1,234,567');
    expect(formatMru(999), 'MRU 999');
    expect(formatMru(0), 'MRU 0');
    expect(formatMru(-10.6), 'MRU -11');
  });

  testWidgets('shows today turn, budget snapshot and unmarked purchases', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        teams: [_lunch],
        states: {
          't1': _state(
            today: {
              'id': 'turn1',
              'turn_date': '2026-12-09',
              'status': 'pending',
              'member_id': 'm2',
              'display_name': 'محمد المختار',
              'position': 2,
            },
            next: 'سيدي عالي',
          ),
        },
        overview: _overview(),
        purchases: [
          _purchase('حليب', 'unmarked'),
          _purchase('خبز', 'purchased'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('مرحباً، أحمد'), findsOneWidget);
    expect(find.text('فريق الغداء'), findsOneWidget);
    expect(find.text('الغداء'), findsOneWidget);
    expect(find.text('المسؤول اليوم'), findsOneWidget);
    expect(find.text('محمد المختار'), findsOneWidget);
    expect(find.text('بانتظار العضو · التالي: سيدي عالي'), findsOneWidget);
    expect(find.text('MRU 2,300'), findsOneWidget);
    expect(find.text('متبقٍ من MRU 3,000'), findsOneWidget);
    expect(find.text('MRU 110'), findsOneWidget);
    expect(find.text('تجاوزت الحد اليومي بـ MRU 10'), findsOneWidget);
    expect(find.text('حليب'), findsOneWidget);
    expect(find.text('خبز'), findsNothing);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
  });

  testWidgets('no turn yet shows the next member and opens the team', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        teams: [_lunch],
        states: {'t1': _state(next: 'أحمد ولد محمد')},
        overview: _overview(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('لم يبدأ دور اليوم بعد'), findsOneWidget);
    expect(find.text('التالي: أحمد ولد محمد'), findsOneWidget);
    await tester.tap(find.text('فتح الفريق'));
    await tester.pumpAndSettle();
    expect(find.text('team route t1'), findsOneWidget);
  });

  testWidgets('empty states link to available teams and budget setup', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(overview: _overview(withPlan: false)));
    await tester.pumpAndSettle();

    expect(find.text('إعداد الميزانية'), findsOneWidget);
    await tester.tap(find.text('الفرق المتاحة'));
    await tester.pumpAndSettle();
    expect(find.text('directory route'), findsOneWidget);
  });

  testWidgets('budget failure keeps the turn section and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        teams: [_lunch],
        states: {'t1': _state(next: 'سيدي عالي')},
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تعذر تحميل الميزانية'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);
    expect(find.text('فريق الغداء'), findsOneWidget);
  });

  testWidgets('a team whose turn state fails still renders and opens', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(teams: [_lunch], overview: _overview()));
    await tester.pumpAndSettle();

    expect(find.text('تعذر تحميل حالة الدور'), findsOneWidget);
    expect(find.text('فتح الفريق'), findsOneWidget);
  });

  testWidgets('full board fits a 320px RTL screen', (tester) async {
    tester.view.physicalSize = const Size(320, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: _wrap(
          teams: [_lunch],
          states: {'t1': _state(next: 'سيدي عالي')},
          overview: _overview(),
          purchases: [_purchase('حليب', 'unmarked')],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('MRU 2,300'), findsOneWidget);
  });
}
