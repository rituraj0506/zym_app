// Plans list (active only, sorted, per month, stop offering asks first) and
// the plan form (fixed lengths, each once, named after the length; price, confirm,
// goes back once after saving, server errors kept on screen, edit note).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/features/plan/presentation/cubit/plan_state.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/add_plan__page.dart';
import 'package:zymmanagement/owner/features/plan/presentation/pages/plan_details_page.dart';
import 'package:zymmanagement/owner/models/gym_plan_response.dart';
import 'package:zymmanagement/owner/models/plan_choices.dart';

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

/// planSample without the plans of these lengths.
List<Map<String, dynamic>> without(List<int> months) =>
    planSample.where((p) => !months.contains(p['durationInMonths'])).toList();

ListTile choice(WidgetTester t, String name) => t.widget(find.widgetWithText(ListTile, name));

void main() {
  setUpAll(loadRealFonts);

  test('the label in Add member: old plans also show their length', () {
    String label(String name, int months) => planLabel(GymPlan(planName: name, durationInMonths: months));
    expect(label('Monthly', 1), 'Monthly');
    expect(label('1 Year', 12), '1 Year');
    expect(label('Summer Offer', 2), 'Summer Offer (2 mo)');
    expect(label('Monthly', 3), 'Monthly (3 mo)');
  });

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
    testWidgets('active plans, shortest first, with per-month price', (t) async {
      await pumpList(t, FakePlans(planSample));
      expect(find.text('4 active plans'), findsOneWidget);
      expect(find.text('Not offered'), findsNothing);
      expect(find.text('42 active members'), findsOneWidget);
      expect(find.text('Inactive'), findsNothing); // the old always-0 counter is gone
      final y1 = t.getTopLeft(find.text('1 Month')).dy;
      final y12 = t.getTopLeft(find.text('Annual')).dy;
      expect(y1, lessThan(y12));
      expect(find.text('\u20B91,333 / month'), findsOneWidget);
    });

    testWidgets('a stopped plan is listed apart and can be offered again', (t) async {
      final cubit = FakePlans([planSample[1], stoppedSample]);
      await pumpList(t, cubit);
      expect(find.text('1 active plan'), findsOneWidget);
      expect(find.text('Not offered'), findsOneWidget);
      expect(find.textContaining('3 active members'), findsOneWidget);
      await t.tap(find.text('Offer again'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['enable old']);
      expect(find.text('2 active plans'), findsOneWidget);
      expect(find.text('Not offered'), findsNothing);
    });

    testWidgets('a refused "Offer again" shows why; the list stays', (t) async {
      final cubit = FakePlans([planSample[1], stoppedSample], saveError: 'You already offer "Monthly".');
      await pumpList(t, cubit);
      await t.tap(find.text('Offer again'));
      await t.pumpAndSettle();
      expect(find.text('You already offer "Monthly".'), findsOneWidget);
      expect(find.text('Old Offer'), findsOneWidget);
    });

    testWidgets('stopping the only plan warns; then it can be offered again', (t) async {
      final cubit = FakePlans([planSample[1]]);
      await pumpList(t, cubit);
      await t.tap(find.byTooltip('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Stop offering'));
      await t.pumpAndSettle();
      expect(find.textContaining('This is your only plan'), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, 'Stop offering'));
      await t.pumpAndSettle();
      expect(find.textContaining('No active plan'), findsOneWidget);
      expect(find.text('Add plan'), findsOneWidget);
      expect(find.text('Offer again'), findsOneWidget);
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

    testWidgets('load error: Try again', (t) async {
      final cubit = FakePlans(const [], loadError: 'No internet connection');
      await pumpList(t, cubit);
      expect(find.text('Could not load plans'), findsOneWidget);
      final before = cubit.loads;
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(cubit.loads, before + 1);
    });

    testWidgets('after saving a new plan, Back from the list goes home (no second list)', (t) async {
      final cubit = FakePlans(without([6]));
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
      await t.enterText(find.byType(TextFormField).first, '6500');
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(find.text('4 active plans'), findsOneWidget); // back on the list, reloaded
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('plan form', () {
    testWidgets('each choice → its own name and months', (t) async {
      for (final MapEntry(key: months, value: name) in planChoices.entries) {
        final cubit = FakePlans(const []);
        await pumpForm(t, cubit);
        await t.tap(find.widgetWithText(ListTile, name));
        await t.enterText(find.byType(TextFormField).first, '4000');
        await t.pump();
        await t.tap(find.text('Create plan'));
        await t.pumpAndSettle();
        await t.tap(find.text('Create'));
        await t.pumpAndSettle();
        expect(cubit.calls, ['create $name $months 4000']);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('no typed name and no other length', (t) async {
      await pumpForm(t, FakePlans(const []));
      expect(find.text('Plan name'), findsNothing);
      expect(find.byType(TextFormField), findsNWidgets(2)); // price, description
      expect(find.byType(ListTile), findsNWidgets(4));
      expect(find.byIcon(Icons.add_rounded), findsNothing);
    });

    testWidgets('per-month price, and the confirm step asks first', (t) async {
      final cubit = FakePlans(without([3, 6]));
      await pumpForm(t, cubit); // 3 Months is the first free one
      await t.enterText(find.byType(TextFormField).first, '4000');
      await t.pump();
      expect(find.textContaining('\u20B91,333 / month'), findsOneWidget);
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      expect(find.text('Create this plan?'), findsOneWidget);
      await t.tap(find.text('Go back'));
      await t.pumpAndSettle();
      expect(cubit.calls, isEmpty);
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['create 3 Months 3 4000']);
      expect(find.text('home'), findsOneWidget); // went back once
      expect(find.text('Plan created successfully'), findsOneWidget);
    });

    testWidgets('a length already in use shows "Added" and can\'t be chosen', (t) async {
      final cubit = FakePlans(without([6, 12]));
      await pumpForm(t, cubit);
      expect(find.text('Added'), findsNWidgets(2));
      expect(choice(t, 'Monthly').enabled, isFalse);
      expect(choice(t, '1 Year').enabled, isTrue);
      await t.tap(find.widgetWithText(ListTile, 'Monthly'), warnIfMissed: false);
      await t.pump();
      expect(choice(t, '6 Months').selected, isTrue);
    });

    testWidgets('all four added: says so, and nothing can be created', (t) async {
      await pumpForm(t, FakePlans(planSample));
      expect(find.textContaining('All plans are already added'), findsOneWidget);
      expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Create plan')).onPressed, isNull);
    });

    testWidgets('an old 2-month plan and a stopped plan take no choice away', (t) async {
      await pumpForm(t, FakePlans([
        {'_id': 'o', 'planName': 'Summer Offer', 'durationInMonths': 2, 'price': 1, 'isActive': true},
        {'_id': 's', 'planName': 'Monthly', 'durationInMonths': 1, 'price': 1, 'isActive': false},
      ]));
      expect(find.text('Added'), findsNothing);
    });

    testWidgets('plans can\'t be loaded: all choices are offered, the server decides', (t) async {
      final cubit = FakePlans(const [], loadError: 'No internet connection');
      await pumpForm(t, cubit);
      await t.enterText(find.byType(TextFormField).first, '900');
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['create Monthly 1 900']);
    });

    testWidgets('price is required', (t) async {
      final cubit = FakePlans(without([3]));
      await pumpForm(t, cubit);
      await t.tap(find.text('Create plan'));
      await t.pump();
      expect(find.text('Enter the price'), findsOneWidget);
      expect(cubit.calls, isEmpty);
    });

    testWidgets('a server error (e.g. same length exists) keeps the form', (t) async {
      final cubit = FakePlans(without([3]), saveError: 'A plan for 3 month(s) already exists ("Quarterly").');
      await pumpForm(t, cubit);
      await t.enterText(find.byType(TextFormField).first, '3900');
      await t.tap(find.text('Create plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Create'));
      await t.pumpAndSettle();
      expect(find.textContaining('already exists'), findsOneWidget);
      expect(find.text('New plan'), findsOneWidget);
    });

    testWidgets('edit: filled in, says what a new price changes, saves', (t) async {
      final cubit = FakePlans(planSample);
      final quarterly = plansOf(planSample).data!.firstWhere((p) => p.id == 'p3');
      await pumpForm(t, cubit, plan: quarterly);
      expect(find.text('Edit plan'), findsOneWidget);
      expect(find.textContaining('Past payments stay as they are. The length can\'t be changed'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '4000'), findsOneWidget);
      expect(find.byType(ListTile), findsNothing); // no other length
      await t.enterText(find.widgetWithText(TextFormField, '4000'), '4200');
      await t.tap(find.text('Save plan'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      await t.pumpAndSettle();
      expect(cubit.calls, ['update p3 Quarterly 3 4200']);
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
