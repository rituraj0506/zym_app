import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../network/app_error.dart';
import '../../../../../widgets/ui.dart';
import '../../../../api_service/visits_api_service.dart';
import '../widgets/month_calendar.dart';

/// All visits of the member, month by month, back to the first one.
class VisitsPage extends StatefulWidget {
  /// The server's day; its month is shown first.
  final DateTime today;
  const VisitsPage({super.key, required this.today});

  @override
  State<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends State<VisitsPage> {
  static final _key = DateFormat('yyyy-MM');
  static final _time = DateFormat('h:mm a');

  late DateTime _month = DateTime(widget.today.year, widget.today.month);
  final _loaded = <String, VisitMonth>{};
  final _failed = <String, String>{};
  String? _firstMonth;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final key = _key.format(_month);
    if (_failed.remove(key) != null) setState(() {});
    try {
      final month = await VisitsApiService.month(key);
      _loaded[key] = month;
      _firstMonth = month.firstMonth;
    } catch (e) {
      _failed[key] = errorText(e);
    }
    if (mounted) setState(() {});
  }

  void _go(int months) {
    setState(() => _month = DateTime(_month.year, _month.month + months));
    if (!_loaded.containsKey(_key.format(_month))) _load();
  }

  @override
  Widget build(BuildContext context) {
    final key = _key.format(_month);
    final month = _loaded[key];
    final first = _firstMonth;

    return Scaffold(
      appBar: AppBar(title: const Text('Your visits')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppGap.m),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Month before',
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed:
                            first != null && key.compareTo(first) > 0 ? () => _go(-1) : null,
                      ),
                      Expanded(
                        child: Text(DateFormat('MMMM yyyy').format(_month),
                            textAlign: TextAlign.center, style: AppText.section),
                      ),
                      IconButton(
                        tooltip: 'Month after',
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: key.compareTo(_key.format(widget.today)) < 0
                            ? () => _go(1)
                            : null,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: month != null
                      ? _visits(month.visits)
                      : _failed.containsKey(key)
                          ? ErrorView(_failed[key]!,
                              title: "Couldn't load your visits",
                              onRetry: _load)
                          : const LoadingList(first: 300, rows: 3, rowHeight: 56, top: AppGap.s),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _visits(List<Visit> visits) => ListView(
        padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
        children: [
          AppCard(
            child: MonthCalendar(
              month: _month,
              visited: {for (final v in visits) v.day.day},
              today: widget.today,
            ),
          ),
          const SizedBox(height: AppGap.s),
          SectionTitle(switch (visits.length) {
            0 => 'No visits in this month',
            1 => '1 visit',
            final n => '$n visits',
          }),
          if (visits.isNotEmpty)
            DetailCard([
              for (final v in visits.reversed)
                DetailRow(DateFormat('EEE, d MMM').format(v.day), _times(v)),
            ]),
        ],
      );

  static String _times(Visit v) {
    if (v.checkIn == null) return 'Visited';
    final from = _time.format(v.checkIn!);
    return v.checkOut == null ? 'In at $from' : '$from to ${_time.format(v.checkOut!)}';
  }
}
