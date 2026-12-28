// The theme and the shared parts in lib/widgets/ (step 4.2).
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zymmanagement/theme/app_theme.dart';
import 'package:zymmanagement/widgets/ui.dart';

import 'screens/screenshot_helper.dart';

double contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (l[1] + .05) / (l[0] + .05);
}

const long = 'Venkatanarasimharajuvaripeta Subramaniam Krishnamurthy of the early morning batch';

/// Every shared part, with long texts.
Widget everyPart() => ListView(
      padding: const EdgeInsets.all(AppGap.page),
      children: [
        const SectionTitle(long, action: 'See all'),
        Row(children: [
          Expanded(child: NumberTile(value: '₹12,34,56,789', label: long, onTap: () {})),
          const SizedBox(width: AppGap.m),
          const Expanded(child: NumberTile(value: '187', label: 'Active members')),
        ]),
        AppCard(
          padding: EdgeInsets.zero,
          child: AppListRow(
            title: long,
            detail: long,
            leading: const InitialsAvatar(long),
            trailing: AppButton.soft('Renew', onPressed: () {}),
          ),
        ),
        for (final s in Status.values) StatusLabel(long, s),
        AppButton(long, icon: Icons.add, onPressed: () {}),
        AppButton(long, busy: true, onPressed: () {}),
        AppButton.danger(long, onPressed: () {}),
        const AppButton.soft(long, onPressed: null),
      ],
    );

Widget app(Widget child, {double text = 1}) => MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(text)), child: w!),
      home: Scaffold(body: child),
    );

void main() {
  setUpAll(loadRealFonts);

  group('Theme', () {
    test('every text colour can be read on its grounds', () {
      final pairs = <String, (Color, Color)>{
        for (final (name, c) in [
          ('primary', AppColors.primary),
          ('text', AppColors.textPrimary),
          ('second text', AppColors.textSecondary),
          ('hint', AppColors.hint),
          ('success', AppColors.success),
          ('warning', AppColors.warning),
          ('error', AppColors.error),
        ]) ...{
          '$name on a card': (c, AppColors.card),
          '$name on the page': (c, AppColors.background),
        },
        for (final s in Status.values) 'label ${s.name}': (s.color, s.ground),
        'soft button': (AppColors.primaryDark, AppColors.primaryLight),
        'link on tint': (AppColors.primary, AppColors.primaryLight),
        'unusable button': (AppColors.textSecondary, AppColors.border),
        'scanner warning': (AppColors.warningOnDark, Colors.black),
      };
      pairs.forEach((name, p) =>
          expect(contrast(p.$1, p.$2), greaterThanOrEqualTo(4.5), reason: name));
    });

    test('the font of the theme is in the app, in every weight used', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(AppTheme.lightTheme.textTheme.bodyLarge!.fontFamily, AppText.family);
      final manifest = await rootBundle.loadString('FontManifest.json');
      expect(manifest, contains('"family":"Manrope"'));
      for (final w in [400, 500, 600, 700, 800]) {
        expect(manifest, contains('"weight":$w'));
      }
      expect(File('asset/fonts/Manrope-OFL.txt').existsSync(), isTrue);
    });

    testWidgets('buttons, dialogs and app bars use the font too', (t) async {
      await t.pumpWidget(MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          appBar: AppBar(title: const Text('Bar')),
          body: Column(children: [
            FilledButton(onPressed: () {}, child: const Text('Filled')),
            ElevatedButton(onPressed: () {}, child: const Text('Elevated')),
            OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
            TextButton(onPressed: () {}, child: const Text('Text')),
            const AlertDialog(title: Text('Dialog'), content: Text('Content')),
          ]),
        ),
      ));
      for (final s in ['Bar', 'Filled', 'Elevated', 'Outlined', 'Text', 'Dialog', 'Content']) {
        final style = t.renderObject<RenderBox>(find.text(s)) as dynamic;
        expect((style.text as TextSpan).style!.fontFamily, 'Manrope', reason: s);
      }
    });
  });

  group('Shared parts fit', () {
    for (final (width, text) in [(390.0, 1.0), (390.0, 1.3), (320.0, 1.0), (320.0, 1.3)]) {
      testWidgets('long texts, $width wide, text x$text', (t) async {
        usePhoneSize(t, size: Size(width, 2400));
        await t.pumpWidget(app(everyPart(), text: text));
        await t.pump();
        expect(t.takeException(), isNull);
      });

      testWidgets('empty and error, $width wide, text x$text, little room', (t) async {
        usePhoneSize(t, size: Size(width, 260));
        await t.pumpWidget(app(
            EmptyView(icon: Icons.people, title: long, text: long, action: 'Add', onAction: () {}),
            text: text));
        expect(t.takeException(), isNull);
        await t.pumpWidget(app(ErrorView(long, onRetry: () {}), text: text));
        expect(t.takeException(), isNull);
      });
    }
  });

  group('Button', () {
    testWidgets('two quick taps do the work once, and it can be used again after', (t) async {
      var calls = 0;
      final work = Completer<void>();
      await t.pumpWidget(app(AppButton('Save', onPressed: () {
        calls++;
        return work.future;
      })));
      await t.tap(find.text('Save'));
      await t.tap(find.text('Save')); // before a new frame
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.tap(find.text('Save'));
      expect(calls, 1);

      work.complete();
      await t.pumpAndSettle();
      await t.tap(find.text('Save'));
      expect(calls, 2);
    });

    testWidgets('busy: a spinner, and a tap does nothing', (t) async {
      var calls = 0;
      await t.pumpWidget(app(AppButton('Save', busy: true, onPressed: () => calls++)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await t.tap(find.text('Save'));
      expect(calls, 0);
    });

    testWidgets('leaving the screen while it works is safe', (t) async {
      final work = Completer<void>();
      await t.pumpWidget(app(AppButton('Save', onPressed: () => work.future)));
      await t.tap(find.text('Save'));
      await t.pumpWidget(app(const SizedBox()));
      work.complete();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  });

  group('Messages and dialogs', () {
    late BuildContext context;
    Future<void> open(WidgetTester t) => t.pumpWidget(app(Builder(builder: (c) {
          context = c;
          return const SizedBox();
        })));

    testWidgets('a new message takes the place of the old one', (t) async {
      await open(t);
      showAppMessage(context, 'Member saved');
      await t.pumpAndSettle();
      showAppMessage(context, 'No internet', failed: true);
      await t.pumpAndSettle();
      expect(find.text('Member saved'), findsNothing);
      expect(find.text('No internet'), findsOneWidget);
      expect(t.widget<SnackBar>(find.byType(SnackBar)).backgroundColor, AppColors.error);
    });

    testWidgets('only the yes button is a yes', (t) async {
      await open(t);
      Future<bool> ask(Future<void> Function() answer) async {
        final result = confirmDialog(context,
            title: 'Delete member?', text: 'This removes them.', yes: 'Delete', danger: true);
        await t.pumpAndSettle();
        await answer();
        await t.pumpAndSettle();
        return result;
      }

      expect(await ask(() => t.tap(find.text('Delete'))), isTrue);
      expect(await ask(() => t.tap(find.text('Cancel'))), isFalse);
      expect(await ask(() => t.tapAt(const Offset(5, 5))), isFalse);
    });

    testWidgets('"Try again" and the action of an empty list call back', (t) async {
      var calls = 0;
      await t.pumpWidget(app(ErrorView('No internet', onRetry: () => calls++)));
      await t.tap(find.text('Try again'));
      await t.pumpWidget(app(EmptyView(
          icon: Icons.people, title: 'No members', action: 'Add member', onAction: () => calls++)));
      await t.tap(find.text('Add member'));
      expect(calls, 2);
    });
  });

  test('initials', () {
    expect(InitialsAvatar.of('Priya Sharma'), 'PS');
    expect(InitialsAvatar.of('  asha  '), 'AS');
    expect(InitialsAvatar.of('Ram Kumar Das'), 'RK');
    expect(InitialsAvatar.of(''), '?');
    expect(InitialsAvatar.of('🙂 Asha'), '🙂A');
  });

  testWidgets('screenshot: shared parts', (t) async {
    usePhoneSize(t, size: const Size(390, 940));
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: app(ListView(padding: const EdgeInsets.all(AppGap.page), children: [
        const Text('₹1,28,400', style: AppText.hero),
        const Text('₹4,500', style: AppText.number),
        const Text('Iron Fit Gym', style: AppText.title),
        SectionTitle('Plans ending soon', action: 'See all', onAction: () {}),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            AppListRow(
                title: 'Priya Sharma',
                detail: 'Ends today',
                detailColor: AppColors.error,
                leading: const InitialsAvatar('Priya Sharma'),
                trailing: AppButton.soft('Renew', onPressed: () {})),
            const Divider(height: 1),
            const AppListRow(
                title: 'Arjun Mehta',
                detail: '3 Months, till 29 Dec',
                leading: InitialsAvatar('Arjun Mehta'),
                trailing: StatusLabel('Active', Status.good)),
          ]),
        ),
        const SizedBox(height: AppGap.m),
        const Row(children: [
          Expanded(child: NumberTile(value: '187', label: 'Active members')),
          SizedBox(width: AppGap.m),
          Expanded(child: NumberTile(value: '36', label: 'Expired', color: AppColors.error)),
        ]),
        const SizedBox(height: AppGap.m),
        const Wrap(spacing: 8, runSpacing: 8, children: [
          StatusLabel('Active', Status.good),
          StatusLabel('Ends in 3 days', Status.attention),
          StatusLabel('Expired', Status.bad),
          StatusLabel('Removed', Status.neutral),
        ]),
        for (final b in [
          AppButton('Add member', icon: Icons.person_add_alt_1_rounded, onPressed: () {}),
          AppButton('Saving', busy: true, onPressed: () {}),
          AppButton.danger('Delete member', onPressed: () {}),
          const AppButton('Save', onPressed: null),
        ]) ...[const SizedBox(height: AppGap.m), b],
        SizedBox(
            height: 230,
            child: ErrorView('No internet connection. Please check and try again.',
                onRetry: () {})),
      ])),
    ));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    await savePng(t, key, 'shared_parts');
  }, skip: screenshotDir == null);
}
