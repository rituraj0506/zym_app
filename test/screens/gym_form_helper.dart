// Fills in the gym form (Create gym, Edit gym) in tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zymmanagement/widgets/ui.dart';

Future<void> enterGym(WidgetTester t, String label, String text) =>
    t.enterText(
        find.descendant(of: find.widgetWithText(FieldLabel, label), matching: find.byType(TextFormField)),
        text);

Future<void> chooseTime(WidgetTester t, String field, String hour, String minute, String half) async {
  final f = find.descendant(
      of: find.widgetWithText(AppPickField, field), matching: find.byType(InkWell));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Switch to text input mode'));
  await t.pumpAndSettle();
  final inputs = find.descendant(of: find.byType(TimePickerDialog), matching: find.byType(TextField));
  await t.enterText(inputs.first, hour);
  await t.enterText(inputs.last, minute);
  await t.tap(find.text(half));
  await t.tap(find.text('OK'));
  await t.pumpAndSettle();
}

const opensField = 'Opens';
const closesField = 'Closes';
const gymNameField = 'Gym name';
const streetField = 'Street address';
