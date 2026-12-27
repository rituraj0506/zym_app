// Market release step 3.3: members from an Excel or CSV file, and sharing their logins.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:zymmanagement/network/dio_client.dart';
import 'package:zymmanagement/network/retry.dart';
import 'package:zymmanagement/owner/features/member/presentation/cubit/member_state.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/import_members_page.dart';
import 'package:zymmanagement/owner/features/member/presentation/pages/share_logins_page.dart';
import 'package:zymmanagement/theme/app_theme.dart';

import 'screens/members_screen_test.dart' show FakeMemberCubit, membersApp, sampleMembers;
import 'screens/screenshot_helper.dart';

/// Answers by path; keeps the requests and what was sent.
class Server implements HttpClientAdapter {
  final Map<String, FutureOr<(int, Object)> Function(int nth)> answers;
  final paths = <String>[];
  final queries = <Map<String, dynamic>>[];
  final sent = <String>[];
  Server(this.answers);

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final nth = paths.where((p) => p == o.path).length;
    paths.add(o.path);
    queries.add(o.queryParameters);
    sent.add(s == null ? '' : latin1.decode([for (final part in await s.toList()) ...part]));
    final (status, body) = await answers[o.path]!(nth);
    return body is List<int>
        ? ResponseBody.fromBytes(body, status)
        : ResponseBody.fromString(jsonEncode(body), status, headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          });
  }

  @override
  void close({bool force = false}) {}
}

class FakeFiles extends ImportFiles {
  PickedFile? picked;
  Uint8List? shared, saved;
  FakeFiles([this.picked]);
  @override
  Future<PickedFile?> pick() async => picked;
  @override
  Future<void> share(Uint8List bytes, String name, Rect? origin) async => shared = bytes;
  @override
  Future<bool> save(Uint8List bytes, String name) async {
    saved = bytes;
    return true;
  }
}

PickedFile file([String name = 'mine.csv', String text = 'Name,Mobile']) =>
    (name: name, size: text.length, bytes: utf8.encode(text));

Map<String, dynamic> row(int n, String name, String status,
        {List<String> problems = const [], String end = '2030-03-15'}) =>
    {
      'row': n, 'name': name, 'mobNo': '98000000${n.toString().padLeft(2, '0')}', 'status': status, 'problems': problems,
      if (status == 'ready') ...{'planName': 'Monthly', 'joiningDay': '2023-04-10', 'endDay': end},
    };

(int, Object) rows(List<Map<String, dynamic>> r) => (200, {'success': true, 'data': {'rows': r}});
(int, Object) added(int a, int already, int problem) =>
    (200, {'success': true, 'data': {'added': a, 'already': already, 'problem': problem}});

final mixed = [
  row(2, 'Asha Rao', 'ready'),
  row(3, 'Kabir Das', 'ready', end: '2024-01-05'),
  row(4, 'Priya Sharma', 'already'),
  row(5, 'Rohit Kumar', 'problem', problems: ['"Gold" isn\'t one of your plans', "End date isn't a real date (use 15/03/2027)"]),
  row(6, '', 'problem', problems: ['Name is missing']),
];

(int, Object) waiting(List<String> names, int total) => (200, {
      'success': true,
      'pagination': {'totalMembers': total},
      'data': [for (final n in names) {'_id': n, 'name': n, 'mobNo': '9800000001'}],
    });
(int, Object) login(String name) => (200, {
      'success': true,
      'data': {'login': {'name': name, 'gymName': 'Iron House', 'mobNo': '9800000001', 'password': '04827193'}},
    });

void main() {
  setUpAll(loadRealFonts);
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    RetryInterceptor.startingWaits = const [Duration.zero];
  });

  Server serve(Map<String, FutureOr<(int, Object)> Function(int)> answers) {
    final s = Server(answers);
    DioClient.dio.httpClientAdapter = s;
    return s;
  }

  final key = GlobalKey();
  Future<void> open(WidgetTester t, Widget page, {double scale = 1}) async {
    usePhoneSize(t);
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.lightTheme, home: page),
    ));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.tap(find.text(text));
    await t.pumpAndSettle();
  }

  testWidgets('template: shared and saved as the server sent it', (t) async {
    serve({'/members/import/template': (_) => (200, [80, 75, 3, 4])});
    final files = FakeFiles();
    await open(t, ImportMembersPage(files: files));
    await savePng(t, key, 'import_start');
    await tap(t, 'Share template');
    await tap(t, 'Save to this phone');
    expect(files.shared, [80, 75, 3, 4]);
    expect(files.saved, [80, 75, 3, 4]);
    expect(find.text('Template saved'), findsOneWidget);
  });

  testWidgets('choose, review with the problems first, import the same file, result', (t) async {
    final s = serve({
      '/members/import/check': (_) => rows(mixed),
      '/members/import': (_) => added(2, 1, 2),
    });
    await open(t, ImportMembersPage(files: FakeFiles(file())));
    await tap(t, 'Choose file');
    await savePng(t, key, 'import_review');

    expect(find.textContaining("isn't one of your plans"), findsOneWidget);
    expect(find.text('No name'), findsOneWidget);
    expect(t.getTopLeft(find.text('Please correct')).dy, lessThan(t.getTopLeft(find.text('Ready to import')).dy));
    expect(find.text('Monthly, ends on 15 Mar 2030'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -900));
    await t.pumpAndSettle();
    expect(find.text('Monthly, ended on 5 Jan 2024'), findsOneWidget);
    expect(s.paths, ['/members/import/check']); // nothing is saved yet

    await tap(t, 'Import 2 members');
    expect(s.paths.last, '/members/import');
    for (final body in s.sent) {
      expect(body, contains('name="file"; filename="mine.csv"'));
      expect(body, contains('Name,Mobile'));
    }
    expect(find.text('2 members added'), findsOneWidget);
    expect(find.textContaining('2 not imported'), findsOneWidget);
    expect(find.text('Share logins'), findsOneWidget);
    await savePng(t, key, 'import_done');
  });

  testWidgets('no import button when no row is ready', (t) async {
    serve({'/members/import/check': (_) => rows([mixed[2], mixed[4]])});
    await open(t, ImportMembersPage(files: FakeFiles(file())));
    await tap(t, 'Choose file');
    expect(find.textContaining('Import '), findsOneWidget); // only the page title
    expect(find.text('Choose another file'), findsOneWidget);
  });

  testWidgets('a wrong file: the reason; closing the file window: nothing; too big: not sent', (t) async {
    final s = serve({
      '/members/import/check': (_) =>
          (400, {'success': false, 'message': 'The column "End date" is missing. Please use the template.'}),
    });
    final files = FakeFiles();
    await open(t, ImportMembersPage(files: files));
    await tap(t, 'Choose file');
    expect(s.paths, isEmpty);

    files.picked = (name: 'big.xlsx', size: 1024 * 1024 + 1, bytes: Uint8List(1));
    await tap(t, 'Choose file');
    expect(find.text('The file is bigger than 1 MB.'), findsOneWidget);
    expect(s.paths, isEmpty);

    files.picked = file();
    await tap(t, 'Choose file');
    expect(find.textContaining('"End date" is missing'), findsOneWidget);
    expect(find.text('Choose file'), findsOneWidget);
  });

  testWidgets('while importing: no second tap, no leaving; a failure keeps the list', (t) async {
    final gate = Completer<(int, Object)>();
    final s = serve({
      '/members/import/check': (_) => rows(mixed),
      '/members/import': (nth) => nth == 0 ? gate.future : added(2, 1, 2),
    });
    await open(t, ImportMembersPage(files: FakeFiles(file())));
    await tap(t, 'Choose file');
    await t.tap(find.text('Import 2 members'));
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(find.text('Importing'), warnIfMissed: false);
    expect(t.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    gate.complete((500, {'success': false, 'message': 'E11000'}));
    await t.pumpAndSettle();
    expect(s.paths.where((p) => p == '/members/import').length, 1);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    await tap(t, 'Import 2 members');
    expect(find.text('2 members added'), findsOneWidget);
  });

  testWidgets('a waking server: the check is repeated with the whole file, the import is not', (t) async {
    final s = serve({
      '/members/import/check': (nth) => nth == 0 ? (503, {}) : rows(mixed),
      '/members/import': (_) => (503, {}),
    });
    await open(t, ImportMembersPage(files: FakeFiles(file())));
    await tap(t, 'Choose file');
    expect(s.sent.length, 2);
    expect(s.sent[1], contains('Name,Mobile'));
    await tap(t, 'Import 2 members');
    expect(s.paths.where((p) => p == '/members/import').length, 1);
  });

  testWidgets('500 rows and large text fit', (t) async {
    serve({'/members/import/check': (_) => rows([for (var i = 2; i < 502; i++) row(i, 'Mohammed Abdul Rahman Siddiqui', 'ready')])});
    await open(t, ImportMembersPage(files: FakeFiles(file())), scale: 1.3);
    await t.ensureVisible(find.text('Choose file'));
    // A big answer is decoded in an isolate, which needs real time
    await t.runAsync(() async {
      await t.tap(find.text('Choose file'));
      for (var i = 0; i < 100 && find.text('Import 500 members').evaluate().isEmpty; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        await t.pump();
      }
    });
    await t.pumpAndSettle();
    expect(find.text('Import 500 members'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('share logins: one at a time, the shared one leaves the list, then the next 100', (t) async {
    final s = serve({
      '/members/all': (nth) => nth == 0 ? waiting(['Asha', 'Kabir'], 3) : waiting(['Neha'], 1),
      '/members/new-password/Asha': (_) => login('Asha'),
      '/members/new-password/Kabir': (_) => login('Kabir'),
      '/members/new-password/Neha': (_) => login('Neha'),
    });
    await open(t, const ShareLoginsPage());
    expect(s.queries.first, {'page': 1, 'limit': 100, 'needsLogin': 'true'});
    expect(find.text('3 logins to share'), findsOneWidget);
    await savePng(t, key, 'share_logins');

    for (final (name, left) in [('Asha', '2 logins to share'), ('Kabir', '1 login to share'), ('Neha', 'All logins shared')]) {
      await t.tap(find.text('Share login').first);
      await t.pumpAndSettle();
      expect(find.text('Login for $name'), findsOneWidget);
      expect(find.text('04827193'), findsOneWidget);
      await tap(t, 'Done');
      expect(find.text(left), findsOneWidget);
    }
  });

  testWidgets('share logins: a failure keeps the member and says why', (t) async {
    serve({
      '/members/all': (_) => waiting(['Asha'], 1),
      '/members/new-password/Asha': (_) => (404, {'success': false, 'message': 'Member not found'}),
    });
    await open(t, const ShareLoginsPage());
    await tap(t, 'Share login');
    expect(find.text('Member not found'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Share login'), findsOneWidget);
  });

  testWidgets('Members page: import button, and the banner only while logins wait', (t) async {
    serve({'/members/all': (_) => waiting(['Asha'], 1)});
    final cubit = FakeMemberCubit(MemberLoaded(
        members: sampleMembers, hasNextPage: false, currentPage: 1, total: 248, loginNotShared: 92));
    usePhoneSize(t);
    await t.pumpWidget(RepaintBoundary(key: key, child: membersApp(cubit)));
    await t.pumpAndSettle();
    await savePng(t, key, 'members_logins');
    expect(find.text('92 members need a login'), findsOneWidget);

    await tap(t, 'Share');
    expect(find.byType(ShareLoginsPage), findsOneWidget);
    cubit.fixed = MemberLoaded(members: sampleMembers, hasNextPage: false, currentPage: 1, total: 248);
    final before = cubit.loads;
    await t.pageBack();
    await t.pumpAndSettle();
    expect(cubit.loads, before + 1);
    expect(find.textContaining('need a login'), findsNothing);

    await t.tap(find.byTooltip('Import from Excel'));
    await t.pumpAndSettle();
    expect(find.byType(ImportMembersPage), findsOneWidget);
  });
}
