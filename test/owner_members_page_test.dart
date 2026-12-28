// Owner Members tab: tab counts, labels, Not visiting, search, and the list
// staying on screen while add / edit member use the same cubit.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/member/presentation/cubit/active_member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/member_tile.dart';

import 'screens/members_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

Future<void> pumpMembers(WidgetTester t, FakeMemberCubit cubit, {ActiveMemberState? active}) async {
  t.view.physicalSize = const Size(390, 1600) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(membersApp(cubit, active: active));
  await t.pump();
}

void main() {
  // Real Roboto widths, so the tests see what a phone shows.
  setUpAll(loadRealFonts);

  group('labels', () {
    final now = DateTime(2026, 12, 20, 10);
    DateTime at(int days) => DateTime(2026, 12, 20 + days, 12);

    test('membership status sentence', () {
      String l(DateTime? d, [String status = 'active']) => statusInfo(d, status, now).label;
      expect(l(at(0)), 'Ends today');
      expect(l(at(1)), 'Ends tomorrow');
      expect(l(at(7)), 'Ends in 7 days');
      expect(l(at(8)), 'Active till 28 Dec');
      expect(l(at(45)), 'Active till 3 Feb 2027');
      expect(l(at(-1)), 'Expired yesterday');
      expect(l(at(-52)), 'Expired on 29 Oct');
      expect(l(DateTime(2025, 11, 2)), 'Expired on 2 Nov 2025');
      expect(l(at(-3), 'active'), 'Expired on 17 Dec'); // stored status lags: the date wins
      expect(l(at(30), 'inactive'), 'Inactive');
      expect(l(null), 'No end date');
      expect(statusInfo(at(-3), 'active', now).ended, isTrue);
      expect(statusInfo(at(-3), 'active', now).dot, MemberTile.red);
      expect(statusInfo(at(3), 'active', now).dot, MemberTile.amber);
      expect(statusInfo(at(30), 'active', now).dot, MemberTile.green);
    });

    test('last check-in', () {
      String v(DateTime? d) => visitInfo(d, now).label;
      expect(v(null), 'Never checked in');
      expect(v(at(0)), 'Checked in today');
      expect(v(at(-1)), 'Last check-in yesterday');
      expect(v(at(-9)), 'Last check-in 9 days ago');
      expect(v(at(-52)), 'Last check-in on 29 Oct');
    });

    test('initials', () {
      expect(initialsOf('Priya Sharma'), 'PS');
      expect(initialsOf('arjun'), 'AR');
      expect(initialsOf('  '), '?');
    });
  });

  group('page', () {
    testWidgets('header, tab counts and member rows', (t) async {
      await pumpMembers(t, FakeMemberCubit(loadedAll(sampleMembers, 248)));
      expect(find.text('248 members'), findsOneWidget);
      expect(find.text('248'), findsOneWidget);
      expect(find.text('6'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Priya Sharma'), findsOneWidget);
      expect(find.text('Add member'), findsOneWidget);
      expect(find.text('Ends today'), findsOneWidget);
      expect(find.text('Ends in 3 days'), findsOneWidget);
      expect(find.textContaining('Expired on'), findsNWidgets(2));
      expect(find.textContaining('Active till'), findsNWidgets(4));
      expect(find.text('Existing membership'), findsOneWidget);
      expect(find.text('Quarterly'), findsOneWidget);
      expect(find.byTooltip('Call'), findsNWidgets(sampleMembers.length));
    });

    testWidgets('Not visiting tab explains itself and shows the last visit', (t) async {
      await pumpMembers(t, FakeMemberCubit(loadedAll()));
      await t.tap(find.text('Not visiting'));
      await t.pumpAndSettle();
      expect(find.text('Active members with no check-in in the last 7 days.'), findsOneWidget);
      expect(find.text('Last check-in 9 days ago'), findsOneWidget);
      expect(find.text('Rohit Kumar'), findsOneWidget);
      expect(find.text('Priya Sharma'), findsNothing);
    });

    testWidgets('search shows results, clear brings the list back', (t) async {
      await pumpMembers(t, FakeMemberCubit(loadedAll()));
      await t.enterText(find.byType(TextField), 'gupta');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(find.text('1 result'), findsOneWidget);
      expect(find.text('Neha Gupta'), findsOneWidget);
      expect(find.text('Priya Sharma'), findsNothing);
      expect(find.text('Not visiting'), findsNothing); // tabs hidden while searching

      await t.enterText(find.byType(TextField), 'zzz');
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
      expect(find.text('No members found'), findsOneWidget);

      await t.tap(find.byTooltip('Clear'));
      await t.pumpAndSettle();
      expect(find.text('Priya Sharma'), findsOneWidget);
      expect(find.text('Not visiting'), findsOneWidget);
    });

    testWidgets('add / edit member states do not blank the list; a failed save keeps it', (t) async {
      final cubit = FakeMemberCubit(loadedAll());
      await pumpMembers(t, cubit);
      expect(find.text('Priya Sharma'), findsOneWidget);

      cubit.emit(const AddMemberLoading());
      await t.pump();
      expect(find.text('Priya Sharma'), findsOneWidget);

      cubit.allMembers.addAll(sampleMembers);
      cubit.emit(const MemberError('Mobile number already exists'));
      await t.pump();
      expect(find.text('Priya Sharma'), findsOneWidget);
      expect(find.text('Could not load members'), findsNothing);
    });

    testWidgets('a load error with nothing loaded offers Retry', (t) async {
      final cubit = FakeMemberCubit(const MemberError('No internet connection'));
      await pumpMembers(t, cubit);
      expect(find.text('Could not load members'), findsOneWidget);
      expect(find.text('No internet connection'), findsOneWidget);
      final before = cubit.loads;
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(cubit.loads, before + 1);
    });

    testWidgets('empty gym: invitation to add the first member', (t) async {
      await pumpMembers(t, FakeMemberCubit(loadedAll(const [], 0)));
      expect(find.text('No members yet'), findsOneWidget);
      expect(find.text('0 members'), findsOneWidget);
      expect(find.text('Add member'), findsNWidgets(2));
    });

    testWidgets('the end label is never cut: long plan name, ended long ago, large text', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpMembers(
        t,
        FakeMemberCubit(loadedAll([
          member('Mohammed Abdul Rahman Siddiqui', '9800000001', 'expired', -52,
              plan: 'Premium Strength and Cardio Annual', months: 12),
        ])),
      );
      expect(t.takeException(), isNull); // no overflow
      final label = find.textContaining('Expired on');
      expect(label, findsOneWidget);
      final rowRight = t.getRect(find.byTooltip('Call')).left;
      expect(t.getRect(label).right, lessThanOrEqualTo(rowRight));
    });

    testWidgets('a running plan never shows as expired', (t) async {
      await pumpMembers(
        t,
        FakeMemberCubit(loadedAll([member('Asha Rao', '9800000000', 'active', 10)])),
        active: const ActiveMemberLoaded(members: [], hasMore: false, total: 0),
      );
      expect(find.textContaining('Expired'), findsNothing);
      expect(find.textContaining('Active till'), findsOneWidget);
      expect(find.text('1 member'), findsOneWidget);
    });
  });
}
