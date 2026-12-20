// Plans list (active only, sorted, per month, stop offering asks first) and
// the plan form (length, price, suggested name, confirm, goes back once after
// saving, server errors kept on screen, edit note).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_state.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/add_plan__page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/plan_details_page.dart';
import 'package:zymmanagement/owner/models/gym_plan_response.dart';

import 'screens/plans_screen_test.dart';
import 'screens/screenshot_helper.dart' show loadRealFonts;

Future<void> pumpList(WidgetTester t, FakePlans cubit) async {
  t.view.physicalSize = const Size(390, 1600) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(plansApp(cubit));
  await t.pump();
}

/// A home page that opens the form, so "goes back" can be checked.
Future<void> pumpForm(WidgetTester t, FakePlans cubit, {GymPlan? plan}) async {
  t.view.physicalSize = const Size(390, 1600) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(plansApp(
    cubit,
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => AddPlanPage(plan: plan)),
          ),
          child: const Text('home'),
        ),
      ),
    ),
  ));
  await t.tap(find.text('home'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadRealFonts);

  test('labels', () {
    expect(monthsLabel(1), '1 month');
    expect(monthsLabel(6), '6 months');
    expect(perMonthLabel(4000, 3), '\u20B91,333 / month');
    expect(perMonthLabel(1500, 1), isNull);
    expect(perMonthLabel(0, 3), isNull);
  });

  test('a decimal price from the server no longer crashes the plans list', () {
    final p = GymPlansResponse.fromJson({
      'data': [
        {'_id': 'x', 'planName': 'Promo', 'durationInMonths': 1, 'price': 499.5},
      ],
    });
    expect(p.data!.single.price, 500);
  });

  group('plans list', () {
    testWidgets('active plans only, shortest first, with per-month price', (t) async {
      await pumpList(t, FakePlans([
        ...planSample,
        {'_id': 'old', 'planName': 'Old Offer', 'durationInMonths': 2, 'price': 999, 'isActive': false},
      ]));
      expect(find.text('4 active plans'), findsOneWidget);
      expect(find.text('Old Offer'), findsNothing);
      expect(find.text('Inactive'), findsNothing); // the old always-0 counter is gone
      final y1 = t.getTopLeft(find.text('1 Month')).dy;
      final y12 = t.getTopLeft(find.text('Annual')).dy;
      expect(y1, lessThan(y12));
      expect(find.text('\u20B91,333 / month'), findsOneWidget);
    });

    testWidgets('stop offering asks first, then disables and reloads', (t) async {
      final cubit = FakePlans(planSample);
      await pumpList(t, cubit);
      await t.tap(find.byTooltip('More').first); // 1 Month
      await t.pumpAndSettle();
      await t.tap(find.text('Stop offering'));
      await t.pumpAndSettle();
      expect(find.textContaining('Members already on this plan keep their end dates'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(cubit.calls, isEmpty);

      await t.tap(find.byTooltip('More').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Stop offering'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Stop offering'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['disable p1']);
      expect(find.text('3 active plans'), findsOneWidget);
      expect(find.text('Plan disabled successfully'), findsOneWidget);
    });

    testWidgets('empty: create the first plan', (t) async {
      await pumpList(t, FakePlans(const []));
      expect(find.text('No plans yet'), findsOneWidget);
      expect(find.text('Create a plan'), findsOneWidget);
    });

    testWidgets('load error: Retry', (t) async {
      final cubit = FakePlans(const [], loadError: 'No internet connection');
      await pumpList(t, cubit);
      expect(find.text('Could not load plans'), findsOneWidget);
      final before = cubit.loads;
      await t.tap(find.text('Retry'));
      await t.pump();
      expect(cubit.loads, before + 1);
    });

    testWidgets('after saving a new plan, Back from the list goes home (no second list)', (t) async {
      final cubit = FakePlans(planSample);
      t.view.physicalSize = const Size(390, 1600) * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(plansApp(
        cubit,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PlanDetailsPage()),
              ),
              child: const Text('home'),
            ),
          ),
        ),
      ));
      await t.tap(find.text('home'));
      await t.pumpAndSettle();
      await t.tap(find.text('Add plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('6 mo'));
      await t.enterText(find.byType(TextFormField).first, '6500');
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(find.text('5 active plans'), findsOneWidget); // back on the list, reloaded
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('plan form', () {
    testWidgets('length, price, suggested name and the confirm step', (t) async {
      final cubit = FakePlans(planSample);
      await pumpForm(t, cubit);
      await t.tap(find.text('3 mo'));
      await t.pump();
      expect(find.text('3 months'), findsOneWidget);
      await t.enterText(find.byType(TextFormField).first, '4000');
      await t.pump();
      expect(find.textContaining('\u20B91,333 / month'), findsOneWidget);
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      expect(find.text('Create this plan?'), findsOneWidget);
      expect(find.text('Quarterly'), findsWidgets); // name suggested from the length
      await t.tap(find.text('Go back'));
      await t.pumpAndSettle();
      expect(cubit.calls, isEmpty);

      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['create Quarterly 3 4000']);
      expect(find.text('home'), findsOneWidget); // went back once
      expect(find.text('Plan created successfully'), findsOneWidget);
    });

    testWidgets('the stepper goes 1..12 only', (t) async {
      await pumpForm(t, FakePlans(planSample));
      final plus = find.widgetWithIcon(IconButton, Icons.add_rounded);
      for (var i = 0; i < 14; i++) {
        if (t.widget<IconButton>(plus).onPressed == null) break;
        await t.tap(plus);
        await t.pump();
      }
      expect(find.text('12 months'), findsOneWidget);
      expect(t.widget<IconButton>(plus).onPressed, isNull);
      final minus = find.widgetWithIcon(IconButton, Icons.remove_rounded);
      expect(t.widget<IconButton>(minus).onPressed, isNotNull);
    });

    testWidgets('price is required', (t) async {
      final cubit = FakePlans(planSample);
      await pumpForm(t, cubit);
      await t.tap(find.text('Create plan'));
      await t.pump();
      expect(find.text('Enter the price'), findsOneWidget);
      expect(cubit.calls, isEmpty);
    });

    testWidgets('a server error (e.g. same length exists) keeps the form', (t) async {
      final cubit = FakePlans(planSample, saveError: 'A plan for 3 month(s) already exists ("Quarterly").');
      await pumpForm(t, cubit);
      await t.tap(find.text('3 mo'));
      await t.enterText(find.byType(TextFormField).first, '3900');
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(find.text('New plan'), findsOneWidget);
    });

    testWidgets('edit: filled in, with the in-use note, saves the changes', (t) async {
      final cubit = FakePlans(planSample);
      final quarterly = plansOf(planSample).data!.firstWhere((p) => p.id == 'p3');
      await pumpForm(t, cubit, plan: quarterly);
      expect(find.text('Edit plan'), findsOneWidget);
      expect(find.textContaining('price and length can\'t be changed'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '4000'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextFormField, 'Quarterly'), 'Quarterly Plus');
      await t.tap(find.text('Save plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['update p3 Quarterly Plus 3 4000']);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('a plans load somewhere else does not close the form', (t) async {
      final cubit = FakePlans(planSample);
      await pumpForm(t, cubit);
      cubit.emit(PlanDetailsLoaded(plansOf(planSample)));
      await t.pumpAndSettle();
      expect(find.text('New plan'), findsOneWidget);
    });
  });
}
