import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../widgets/ui.dart';
import '../../../../models/gym_profile_response.dart';

/// "05:30 AM" -> 5:30; null when the text is not a time.
TimeOfDay? parseGymTime(String text) {
  final m = RegExp(
    r'^\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])\s*$',
  ).firstMatch(text);
  if (m == null) return null;
  var h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h < 1 || h > 12 || min > 59) return null;
  final pm = m.group(3)!.toUpperCase() == 'PM';
  if (h == 12) h = 0;
  return TimeOfDay(hour: pm ? h + 12 : h, minute: min);
}

/// 5:30 -> "05:30 AM" (the format already stored for gyms).
String formatGymTime(TimeOfDay t) {
  final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
  final period = t.period == DayPeriod.am ? 'AM' : 'PM';
  return '${h.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} $period';
}

/// What the owner fills in about the gym.
typedef GymValues = ({
  String gymName,
  String description,
  String address,
  String city,
  String state,
  String pincode,
  String openingTime,
  String closingTime,
});

GymValues gymValues(GymData? gym) => (
      gymName: (gym?.gymName ?? '').trim(),
      description: (gym?.description ?? '').trim(),
      address: (gym?.address ?? '').trim(),
      city: (gym?.city ?? '').trim(),
      state: (gym?.state ?? '').trim(),
      pincode: (gym?.pincode ?? '').trim(),
      openingTime: (gym?.openingTime ?? '').trim(),
      closingTime: (gym?.closingTime ?? '').trim(),
    );

/// The page to fill in the gym, for Create gym and Edit gym. Going back with
/// something typed asks first.
class GymForm extends StatefulWidget {
  final String title;
  final String saveText;

  /// What the fields show at first; empty for a new gym.
  final GymValues start;

  /// For an edit: nothing to save until something is changed.
  final bool needsChange;
  final bool busy;
  final ValueChanged<GymValues> onSave;

  const GymForm(
      {super.key,
      required this.title,
      required this.saveText,
      required this.start,
      required this.busy,
      required this.onSave,
      this.needsChange = false});

  @override
  State<GymForm> createState() => _GymFormState();
}

class _GymFormState extends State<GymForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.start.gymName);
  late final _description = TextEditingController(text: widget.start.description);
  late final _address = TextEditingController(text: widget.start.address);
  late final _city = TextEditingController(text: widget.start.city);
  late final _state = TextEditingController(text: widget.start.state);
  late final _pincode = TextEditingController(text: widget.start.pincode);
  late String _opens = widget.start.openingTime;
  late String _closes = widget.start.closingTime;

  late final _controllers = [_name, _description, _address, _city, _state, _pincode];

  @override
  void initState() {
    super.initState();
    for (final c in _controllers) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  GymValues get _values => (
        gymName: _name.text.trim(),
        description: _description.text.trim(),
        address: _address.text.trim(),
        city: _city.text.trim(),
        state: _state.text.trim(),
        pincode: _pincode.text.trim(),
        openingTime: _opens,
        closingTime: _closes,
      );

  bool get _changed => _values != widget.start;

  void _save() {
    FocusScope.of(context).unfocus();
    if (validateAndShow(_formKey)) widget.onSave(_values);
  }

  Future<void> _leave() async {
    final discard = await confirmDialog(
      context,
      title: 'Discard changes?',
      text: 'What you filled in is not saved.',
      yes: 'Discard',
      no: 'Keep editing',
      danger: true,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final nothingNew = widget.needsChange && !_changed;
    return PopScope(
      canPop: !_changed || widget.busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          bottomNavigationBar: BottomAction(
            child: AppButton(
              nothingNew ? 'No changes to save' : widget.saveText,
              busy: widget.busy,
              onPressed: nothingNew ? null : _save,
            ),
          ),
          body: Form(
            key: _formKey,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding:
                  const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    children: [
                      _card('Gym', [
                        _field('Gym name', _name),
                        AppTextField(
                          label: 'Description (optional)',
                          hint: 'Facilities, trainers, timings for ladies\u2026',
                          controller: _description,
                          capitalization: TextCapitalization.sentences,
                          maxLines: 4,
                          maxLength: 300,
                        ),
                      ]),
                      const SizedBox(height: AppGap.m),
                      _card('Address', [
                        _field('Street address', _address),
                        _pair(_field('City', _city), _field('State', _state)),
                        AppTextField(
                          label: 'Pincode',
                          controller: _pincode,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          validator: (v) => (v ?? '').trim().length == 6
                              ? null
                              : 'Enter the 6-digit pincode',
                        ),
                      ]),
                      const SizedBox(height: AppGap.m),
                      _card('Opening hours', [
                        _pair(
                          _time('Opens', _opens, const TimeOfDay(hour: 6, minute: 0),
                              (t) => _opens = t),
                          _time('Closes', _closes, const TimeOfDay(hour: 22, minute: 0),
                              (t) => _closes = t),
                        ),
                      ]),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(String title, List<Widget> children) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(title, style: AppText.section)),
            for (final child in children) ...[const SizedBox(height: AppGap.l), child],
          ],
        ),
      );

  Widget _pair(Widget a, Widget b) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: a), const SizedBox(width: AppGap.m), Expanded(child: b)],
      );

  Widget _field(String label, TextEditingController controller) => AppTextField(
        label: label,
        controller: controller,
        capitalization: TextCapitalization.words,
        validator: (v) => (v ?? '').trim().isEmpty ? '$label is required' : null,
      );

  Widget _time(
          String label, String value, TimeOfDay usual, void Function(String) keep) =>
      AppPickField(
        label: label,
        hint: 'Set time',
        text: value.isEmpty ? null : value,
        icon: Icons.schedule_rounded,
        validator: () => value.isEmpty ? 'Set the time' : null,
        onPick: (context) async {
          final picked = await showTimePicker(
            context: context,
            initialTime: parseGymTime(value) ?? usual,
            helpText: 'Gym ${label.toLowerCase()} at',
          );
          if (picked == null || !mounted) return false;
          setState(() => keep(formatGymTime(picked)));
          return true;
        },
      );
}
