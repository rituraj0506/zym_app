// Owner dashboard: the model reads the new API fields (and old cached data
// without them), and the page shows today, member tiles, money, plans ending
// soon and recent check-ins, with empty states.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_cubit.dart';
import 'package:zymmanagement/owner/features/home/presentation/cubit/owner_dashboard_state.dart';
import 'package:zymmanagement/owner/features/home/presentation/pages/owner_dashboard_page.dart';
import 'package:zymmanagement/owner/models/owner_dashboard_response.dart';

import 'screens/owner_dashboard_screen_test.dart' show FakeDashboardCubit, sample;

Future<void> pumpDashboard(WidgetTester t, OwnerDashboardState state) async {
  t.view.physicalSize = const Size(390, 2400) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: BlocProvider<OwnerDashboardCubit>(
      create: (_) => FakeDashboardCubit(state),
      child: const OwnerDashboardPage(),
    ),
  ));
  await t.pump();
}

void main() {
  group('model', () {
    test('reads money, ending soon and recent check-ins', () {
      final d = sample.data!;
      expect(d.stats!.expiringSoon, 25);
      expect(d.stats!.todayCollection, 4500);
      expect(d.stats!.monthCollection, 128400);
      expect(d.expiringMembers.map((m) => m.name), contains('Priya Sharma'));
      expect(d.expiringMembers.first.expiryDate, isNotNull);
      expect(d.recentCheckIns, hasLength(3));
      expect(d.recentCheckIns[1].source, 'manual');
      expect(d.recentCheckIns[2].checkOutTime, isNotNull);
    });

    test('old cached data without the new fields still parses', () {
      final r = OwnerDashboardResponse.fromJson({
        'success': true,
        'data': {
          'stats': {'totalMembers': 3, 'activeMembers': 2},
        },
      });
      expect(r.data!.expiringMembers, isEmpty);
      expect(r.data!.recentCheckIns, isEmpty);
      expect(r.data!.stats!.monthCollection, isNull);
    });

    test('toJson round trip keeps the lists (used for the offline cache)', () {
      final again = OwnerDashboardResponse.fromJson(sample.toJson());
      expect(again.data!.expiringMembers.length, sample.data!.expiringMembers.length);
      expect(again.data!.recentCheckIns.first.name, 'Karan Joshi');
      expect(again.data!.stats!.monthCollection, 128400);
      expect(again.data!.expiringMembers.first.expiryDate,
          sample.data!.expiringMembers.first.expiryDate);
    });
  });

  group('page', () {
    testWidgets('shows today, tiles, money and both lists', (t) async {
      await pumpDashboard(
          t, OwnerDashboardLoaded(dashboardData: sample, isGymSetupComplete: true));

      expect(find.text('Rahul Verma'), findsOneWidget);
      expect(find.text('Iron Fit Gym'), findsOneWidget);
      expect(find.text('Inside now'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('87'), findsOneWidget);
      expect(find.text('\u20B94,500'), findsOneWidget);
      expect(find.text('248 total'), findsOneWidget);
      expect(find.text('187'), findsOneWidget);
      expect(find.text('Ending in 7 days'), findsOneWidget);
      expect(find.text('\u20B91,28,400'), findsOneWidget);
      expect(find.text('Priya Sharma'), findsOneWidget);
      expect(find.text('Ends today'), findsOneWidget);
      expect(find.text('Ends tomorrow'), findsOneWidget);
      expect(find.text('Renew'), findsNWidgets(4));
      expect(find.text('Neha Gupta'), findsOneWidget);
      expect(find.text('Manual'), findsOneWidget);
      expect(find.text('Inside'), findsNWidgets(2));
      expect(find.text('Left'), findsOneWidget);
      expect(find.text('Set up your gym'), findsNothing);
    });

    testWidgets('a large amount does not make the Today card taller', (t) async {
      Future<double> height(int amount) async {
        final json = sample.toJson();
        (json['data']['stats'] as Map)['todayCollection'] = amount;
        await t.pumpWidget(const SizedBox());
        await pumpDashboard(
            t,
            OwnerDashboardLoaded(
                dashboardData: OwnerDashboardResponse.fromJson(json), isGymSetupComplete: true));
        return t
            .getSize(find.ancestor(of: find.text('Inside now'), matching: find.byType(InkWell)))
            .height;
      }

      expect(await height(123456789), await height(0));
    });

    testWidgets('no gym: setup card and empty states', (t) async {
      await pumpDashboard(
        t,
        OwnerDashboardLoaded(
          dashboardData: OwnerDashboardResponse.fromJson({
            'success': true,
            'data': {
              'owner': {'name': 'Rahul Verma'},
              'stats': {'totalMembers': 0},
            },
          }),
          isGymSetupComplete: false,
        ),
      );

      expect(find.text('Set up your gym'), findsOneWidget);
      expect(find.text('Complete setup'), findsOneWidget);
      expect(find.text('Gym not set up yet'), findsOneWidget);
      expect(find.text('No plans ending in the next 7 days.'), findsOneWidget);
      expect(find.text('No check-ins yet today.'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget); // only check-ins
    });

    testWidgets('coming back from a page it opened reloads the numbers', (t) async {
      final cubit = FakeDashboardCubit(
          OwnerDashboardLoaded(dashboardData: sample, isGymSetupComplete: true));
      t.view.physicalSize = const Size(390, 2400) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        navigatorObservers: [_CloseRightAway()],
        home: BlocProvider<OwnerDashboardCubit>.value(
          value: cubit,
          child: const OwnerDashboardPage(),
        ),
      ));
      await t.pump();
      final before = cubit.loads;

      await t.tap(find.text('Renew').first);
      await t.pumpAndSettle();
      expect(cubit.loads, before + 1);

      await t.tap(find.text('Add member'));
      await t.pumpAndSettle();
      expect(cubit.loads, before + 2);
    });

    testWidgets('error state offers retry', (t) async {
      await pumpDashboard(t, OwnerDashboardError('Network error'));
      expect(find.text('Could not load the dashboard'), findsOneWidget);
      expect(find.text('Network error'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}

/// Removes every page the dashboard opens before it is built (those pages
/// need their own cubits), as if the owner came straight back.
class _CloseRightAway extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null) return; // the dashboard itself
    Future.microtask(() => route.navigator?.removeRoute(route));
  }
}
