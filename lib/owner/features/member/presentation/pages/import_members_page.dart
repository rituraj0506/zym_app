import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../api_serves/member_import_api_service.dart';
import '../../../../../network/app_error.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../models/member_import.dart';
import 'share_logins_page.dart';

typedef PickedFile = ({String name, int size, Uint8List? bytes});

/// The phone's own file windows, replaced in tests.
class ImportFiles {
  const ImportFiles();

  Future<PickedFile?> pick() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'xls', 'csv'],
      withData: true,
    );
    final f = picked?.files.firstOrNull;
    return f == null ? null : (name: f.name, size: f.size, bytes: f.bytes);
  }

  Future<void> share(Uint8List bytes, String name, Rect? origin) async {
    final file = File('${(await getTemporaryDirectory()).path}/$name');
    await file.writeAsBytes(bytes);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
      sharePositionOrigin: origin,
    ));
  }

  /// False when the owner closed the window without saving.
  Future<bool> save(Uint8List bytes, String name) async =>
      await FilePicker.saveFile(fileName: name, bytes: bytes) != null;
}

/// Adds a gym's existing members from an Excel or CSV file: the owner sees what is
/// right and wrong in it before anything is saved.
class ImportMembersPage extends StatefulWidget {
  final ImportFiles files;
  const ImportMembersPage({super.key, this.files = const ImportFiles()});

  @override
  State<ImportMembersPage> createState() => _ImportMembersPageState();
}

enum _Busy { share, save, check, import }

class _ImportMembersPageState extends State<ImportMembersPage> {
  static const _templateName = 'gymflow_members.xlsx';
  static const _maxBytes = 1024 * 1024;

  _Busy? _busy;
  String? _error;
  PickedFile? _file;
  List<ImportRow>? _rows;
  ImportResult? _result;

  List<ImportRow> _with(ImportStatus s) => _rows!.where((r) => r.status == s).toList();

  Future<void> _do(_Busy what, Future<void> Function() work) async {
    if (_busy != null) return;
    setState(() {
      _busy = what;
      _error = null;
    });
    try {
      await work();
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _busy = null);
  }

  Future<void> _shareTemplate(BuildContext button) => _do(_Busy.share, () async {
        final bytes = await MemberImportApiService.template();
        if (!button.mounted) return;
        final box = button.findRenderObject() as RenderBox?; // an iPad needs the place
        await widget.files.share(
          bytes,
          _templateName,
          box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        );
      });

  Future<void> _saveTemplate() => _do(_Busy.save, () async {
        final saved = await widget.files.save(await MemberImportApiService.template(), _templateName);
        if (saved && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Template saved')));
        }
      });

  Future<void> _choose() => _do(_Busy.check, () async {
        final file = await widget.files.pick();
        if (file == null) return;
        if (file.size > _maxBytes) throw const AppError('The file is bigger than 1 MB.');
        final bytes = file.bytes;
        if (bytes == null) throw const AppError("The file can't be read. Please choose it again.");
        final rows = await MemberImportApiService.check(bytes, file.name);
        _file = file;
        _rows = rows;
      });

  Future<void> _import() => _do(_Busy.import, () async {
        _result = await MemberImportApiService.run(_file!.bytes!, _file!.name);
      });

  @override
  Widget build(BuildContext context) {
    final body = _result != null
        ? _done(_result!)
        : _rows != null
            ? _review()
            : _start();
    // Leaving halfway would hide whether the members were added
    return PopScope(
      canPop: _busy != _Busy.import,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Import members')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: body),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 1. choose

  Widget _start() => ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Add all your current members at once from an Excel or CSV file.',
            style: TextStyle(fontSize: 14.5, height: 1.4, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          _card('1', 'Get the template', 'An Excel file with your plans in it. Send it to your computer or fill it in on this phone.', [
            Builder(
              builder: (button) => _outlined(
                Icons.share_rounded, 'Share template', _Busy.share, () => _shareTemplate(button)),
            ),
            const SizedBox(height: 8),
            _outlined(Icons.download_rounded, 'Save to this phone', _Busy.save, _saveTemplate),
          ]),
          const SizedBox(height: 12),
          _card('2', 'Fill in your members', 'Name, mobile number, current plan and the date it ends. The payments you already took are not counted again.', const []),
          const SizedBox(height: 12),
          _card('3', 'Choose the filled file', 'You see every member first. Nothing is saved until you tap Import.', [
            _filled('Choose file', _Busy.check, _choose, icon: Icons.upload_file_rounded),
          ]),
          if (_error != null) _errorBox(),
        ],
      );

  Widget _card(String number, String title, String text, List<Widget> actions) => Container(
        padding: const EdgeInsets.all(16),
        decoration: _box(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.primaryLight,
              child: Text(number,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryDark)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary)),
                  if (actions.isNotEmpty) const SizedBox(height: 12),
                  ...actions,
                ],
              ),
            ),
          ],
        ),
      );

  // ---------------------------------------------------------------- 2. review

  Widget _review() {
    final ready = _with(ImportStatus.ready);
    final already = _with(ImportStatus.already);
    final problems = _with(ImportStatus.problem);

    // What needs the owner's attention comes first
    final items = <Widget Function()>[
      () => _summary(ready.length, already.length, problems.length),
      if (problems.isNotEmpty) ...[
        () => _heading('Please correct',
            'These are not imported. Correct them in the file and choose it again, now or later.'),
        for (final r in problems) () => _row(r),
      ],
      if (ready.isNotEmpty) ...[
        () => _heading('Ready to import', 'Please check the end dates.'),
        for (final r in ready) () => _row(r),
      ],
      if (already.isNotEmpty) ...[
        () => _heading('Already added', 'These are your members already and are left as they are.'),
        for (final r in already) () => _row(r),
      ],
    ];

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            itemCount: items.length,
            itemBuilder: (_, i) => items[i](),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Column(
            children: [
              if (_error != null) _errorBox(),
              const SizedBox(height: 12),
              if (ready.isNotEmpty) ...[
                _filled('Import ${_members(ready.length)}', _Busy.import, _import),
                const SizedBox(height: 8),
              ],
              _outlined(Icons.upload_file_rounded, 'Choose another file', _Busy.check, _choose),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summary(int ready, int already, int problems) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: _box(),
        child: Row(
          children: [
            for (final (n, label, color) in [
              (ready, 'Ready', const Color(0xFF15803D)),
              (already, 'Already added', AppColors.textPrimary),
              (problems, 'To correct', problems == 0 ? AppColors.textPrimary : const Color(0xFFB91C1C)),
            ])
              Expanded(
                child: Column(
                  children: [
                    Text('$n', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
                    const SizedBox(height: 2),
                    Text(label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _heading(String title, String text) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ],
        ),
      );

  static String _date(DateTime? d) => d == null ? '' : DateFormat('d MMM yyyy').format(d);

  Widget _row(ImportRow r) {
    const small = TextStyle(fontSize: 12.5, height: 1.4, color: AppColors.textSecondary);
    final now = DateTime.now();
    final ended = r.end != null && r.end!.isBefore(DateTime(now.year, now.month, now.day));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.name.isEmpty ? 'No name' : r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Text('Row ${r.row}', style: small),
            ],
          ),
          if (r.mobNo.isNotEmpty) Text(r.mobNo, style: small),
          for (final p in r.problems)
            Text(p, style: small.copyWith(color: const Color(0xFFB91C1C), fontWeight: FontWeight.w500)),
          if (r.status == ImportStatus.ready) ...[
            Text(
              '${r.planName}, ${ended ? 'ended on' : 'ends on'} ${_date(r.end)}',
              style: small.copyWith(color: AppColors.textPrimary, fontWeight: FontWeight.w500),
            ),
            Text('Joined on ${_date(r.joining)}', style: small),
            if (r.known)
              Text('Already uses GymFlow. They keep their login. Please check the number.',
                  style: small.copyWith(color: AppColors.primaryDark)),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 3. done

  Widget _done(ImportResult r) => ListView(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
        children: [
          Icon(r.added > 0 ? Icons.check_circle_rounded : Icons.info_rounded,
              size: 64, color: r.added > 0 ? AppColors.success : AppColors.hint),
          const SizedBox(height: 16),
          Text(
            '${_members(r.added)} added',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            [
              if (r.already > 0) '${_members(r.already)} already in your gym.',
              if (r.problem > 0)
                '${r.problem} not imported. Correct ${r.problem == 1 ? 'it' : 'them'} in the file and import the same file again.',
              if (r.added > 0) 'Next, send the members their logins so they can use the app.',
            ].join('\n'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 28),
          if (r.added > 0) ...[
            _filled(
              'Share logins',
              null,
              () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const ShareLoginsPage())),
            ),
            const SizedBox(height: 8),
          ],
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(r.added > 0 ? 'Later' : 'Done'),
          ),
        ],
      );

  // ---------------------------------------------------------------- parts

  static String _members(int n) => '$n ${n == 1 ? 'member' : 'members'}';

  BoxDecoration _box() => BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      );

  Widget _spinner([Color? color]) => SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );

  Widget _filled(String label, _Busy? own, VoidCallback onTap, {IconData? icon}) {
    final busy = own != null && _busy == own;
    return FilledButton.icon(
      onPressed: _busy == null ? onTap : null,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
      icon: busy ? _spinner() : (icon == null ? null : Icon(icon, size: 20)),
      label: Text(busy ? (own == _Busy.import ? 'Importing' : 'Checking the file') : label),
    );
  }

  Widget _outlined(IconData icon, String label, _Busy own, VoidCallback onTap) => OutlinedButton.icon(
        onPressed: _busy == null ? onTap : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(46),
          side: const BorderSide(color: AppColors.border),
        ),
        icon: _busy == own ? _spinner() : Icon(icon, size: 18),
        label: Text(label),
      );

  Widget _errorBox() => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.redBg, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded, size: 20, color: Color(0xFFB91C1C)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(_error!, style: const TextStyle(fontSize: 13, height: 1.4, color: Color(0xFFB91C1C))),
            ),
          ],
        ),
      );
}
