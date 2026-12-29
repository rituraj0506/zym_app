// Fills in the owner's member form in tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/owner/models/member_response.dart';

const startDateHint = 'Today';

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, String hint, String text) =>
    t.enterText(find.widgetWithText(TextFormField, hint), text);

Future<void> choosePlan(WidgetTester t, String plan) async {
  await _tap(t, find.byType(DropdownButtonFormField<String>).last);
  await t.tap(find.textContaining(plan).last);
  await t.pumpAndSettle();
}

Future<void> choosePayment(WidgetTester t, String mode) => _tap(t, find.text(mode));

Future<void> chooseExisting(WidgetTester t, bool existing) =>
    _tap(t, find.text(existing ? 'Already a member' : 'New member'));

/// The optional fields are closed at first when a member is added.
Future<void> openMoreDetails(WidgetTester t) async {
  if (find.text('Enter age').hitTestable().evaluate().isNotEmpty) return;
  if (find.text('Save changes').evaluate().isNotEmpty) return; // open from the start in Edit
  await _tap(t, find.text('More details (optional)'));
}

Future<void> save(WidgetTester t) =>
    _tap(t, find.textContaining(RegExp(r'^Save (member|changes)$')));

/// A member of long ago with every field filled in.
MemberData formMember({required bool existing}) => MemberData.fromJson({
      '_id': 'm1',
      'name': 'Rahul Verma',
      'mobNo': '9876543210',
      'age': 27,
      'aadhaarNo': '123412341234',
      'user': {'_id': 'u1', 'name': 'Rahul Verma', 'email': 'rahul@test.local', 'mobNo': '9876543210'},
      'plan': {'_id': 'p3', 'planName': 'Quarterly', 'durationInMonths': 3, 'price': 4000},
      'memberStatus': 'active',
      'isExistingMember': existing,
      'joiningDate': '2023-04-10T06:30:00.000Z',
      'expiryDate': '2027-03-15T12:00:00.000Z',
      'lastAttendanceDate': '2026-12-20T06:30:00.000Z',
      'createdAt': '2026-10-01T06:30:00.000Z',
    });
