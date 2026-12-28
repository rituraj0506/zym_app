enum ImportStatus { ready, already, problem }

/// One row of the owner's file, as the server read it.
class ImportRow {
  final int row;
  final String name;
  final String mobNo;
  final ImportStatus status;
  final List<String> problems;
  final String planName;
  final DateTime? joining;
  final DateTime? end;

  /// Uses GymFlow already (another gym): joins with the login they have.
  final bool known;

  const ImportRow({
    this.known = false,
    required this.row,
    required this.name,
    required this.mobNo,
    required this.status,
    this.problems = const [],
    this.planName = '',
    this.joining,
    this.end,
  });

  factory ImportRow.fromJson(Map json) => ImportRow(
        row: (json['row'] as num?)?.toInt() ?? 0,
        name: '${json['name'] ?? ''}',
        mobNo: '${json['mobNo'] ?? ''}',
        // Anything unknown is not imported, so it must not look ready
        status: ImportStatus.values.asNameMap()[json['status']] ?? ImportStatus.problem,
        problems: [for (final p in json['problems'] as List? ?? const []) '$p'],
        planName: '${json['planName'] ?? ''}',
        joining: DateTime.tryParse('${json['joiningDay']}'),
        end: DateTime.tryParse('${json['endDay']}'),
        known: json['known'] == true,
      );
}

typedef ImportResult = ({int added, int already, int problem});
