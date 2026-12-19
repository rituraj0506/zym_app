import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../api_serves/self_attendance_api_service.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../../utils/location_helper.dart';

/// Owner: the gym's attendance QR (to print, or keep open on the desk), the gym
/// location for the geofence, the radius, and QR rotation.
class GymAttendanceSettingsPage extends StatefulWidget {
  const GymAttendanceSettingsPage({super.key});

  @override
  State<GymAttendanceSettingsPage> createState() => _GymAttendanceSettingsPageState();
}

class _GymAttendanceSettingsPageState extends State<GymAttendanceSettingsPage> {
  static const radiusChoices = [50, 100, 150, 200, 300, 500];

  final GlobalKey _qrKey = GlobalKey();

  Map<String, dynamic>? _data;
  String? _loadError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final res = await SelfAttendanceApiService.getSettings();
      if (mounted) setState(() => _data = Map<String, dynamic>.from(res["data"]));
    } catch (e) {
      if (mounted) setState(() => _loadError = _errorText(e));
    }
  }

  String _errorText(Object e) =>
      (e is Map ? e["message"]?.toString() : null) ?? "Something went wrong";

  Future<void> _run(Future<Map<String, dynamic>> Function() call, {String? okMessage}) async {
    setState(() => _saving = true);
    try {
      final res = await call();
      if (!mounted) return;
      setState(() => _data = Map<String, dynamic>.from(res["data"]));
      _snack(okMessage ?? res["message"]?.toString() ?? "Saved", ok: true);
    } catch (e) {
      if (mounted) _snack(_errorText(e), ok: false);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String text, {required bool ok}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      backgroundColor: ok ? AppColors.success : AppColors.error,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
        content: Text(body, style: const TextStyle(height: 1.4)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Cancel")),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return r == true;
  }

  // ---------------------------------------------------------------- actions

  Future<void> _setLocationHere() async {
    setState(() => _saving = true);
    LocationFix fix;
    try {
      fix = await LocationHelper.getFix(timeout: const Duration(seconds: 15));
    } on LocationProblem catch (p) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(p.message, ok: false);
        if (p.type == "denied-forever") LocationHelper.openSettings();
        if (p.type == "service-off") LocationHelper.openLocationSettings();
      }
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);

    final acc = fix.accuracy.round();
    final ok = await _confirm(
      "Save gym location?",
      "Stand inside the gym when you save this.\n\n"
          "GPS accuracy now: about $acc m."
          "${acc > 50 ? "\nThat's weak. Go near the entrance or a window and try again for a better spot." : ""}",
      "Save",
    );
    if (!ok) return;

    await _run(
      () => SelfAttendanceApiService.updateSettings(lat: fix.lat, lng: fix.lng),
      okMessage: "Gym location saved",
    );
  }

  Future<void> _rotate() async {
    final ok = await _confirm(
      "Make a new QR?",
      "The current QR stops working at once, including every printed copy. "
          "Use this if a photo of the QR was shared.\n\nPrint the new QR and replace the old one.",
      "Make new QR",
    );
    if (!ok) return;
    await _run(SelfAttendanceApiService.rotateQr);
  }

  Future<void> _shareQr() async {
    try {
      final boundary = _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final ui.Image image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File("${dir.path}/gym_attendance_qr_v${_data?["qrVersion"] ?? 1}.png");
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: "Attendance QR for ${_data?["gymName"] ?? "the gym"}. Print it and fix it at the entrance.",
      ));
    } catch (e) {
      if (mounted) _snack("Couldn't share the QR", ok: false);
    }
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text("Self Check-in"),
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: _data == null
          ? Center(
              child: _loadError == null
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_loadError!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(onPressed: _load, child: const Text("Try again")),
                    ]),
            )
          : AbsorbPointer(
              absorbing: _saving,
              child: Stack(children: [
                RefreshIndicator(onRefresh: _load, child: _content()),
                if (_saving) const LinearProgressIndicator(),
              ]),
            ),
    );
  }

  Widget _content() {
    final d = _data!;
    final location = d["location"] as Map?;
    final hasLocation = location != null;
    final radius = (d["radiusM"] as num?)?.toInt() ?? 150;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
      children: [
        if (!hasLocation)
          _banner(
            "Set the gym location to turn on member self check-in.",
            AppColors.warning,
          ),

        // QR
        _card(children: [
          RepaintBoundary(
            key: _qrKey,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                Text(
                  d["gymName"]?.toString() ?? "",
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.black),
                ),
                const SizedBox(height: 4),
                const Text("Scan with the GymFlow app to check in",
                    style: TextStyle(fontSize: 13, color: Colors.black54)),
                const SizedBox(height: 12),
                QrImageView(
                  data: d["qr"].toString(),
                  version: QrVersions.auto,
                  size: 230,
                  backgroundColor: Colors.white,
                ),
                Text("QR v${d["qrVersion"]}", style: const TextStyle(fontSize: 11, color: Colors.black38)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                onPressed: _shareQr,
                icon: const Icon(Icons.share_rounded, size: 18),
                label: const Text("Share / Print"),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _rotate,
                icon: const Icon(Icons.autorenew_rounded, size: 18),
                label: const Text("New QR"),
              ),
            ),
          ]),
        ]),

        // Location + radius
        _sectionTitle("GYM LOCATION"),
        _card(children: [
          Row(children: [
            Icon(hasLocation ? Icons.location_on_rounded : Icons.location_off_rounded,
                color: hasLocation ? AppColors.success : AppColors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                hasLocation ? "Location saved" : "Not set yet",
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text(
            "Stand inside the gym and tap the button. A scan counts only within the distance below.",
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.35),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: _setLocationHere,
              icon: const Icon(Icons.my_location_rounded, size: 18),
              label: Text(hasLocation ? "Update to my current location" : "Set gym location here"),
            ),
          ),
          const SizedBox(height: 16),
          const Text("Allowed distance", style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in radiusChoices)
                ChoiceChip(
                  label: Text("$r m"),
                  selected: r == radius,
                  onSelected: (_) => r == radius
                      ? null
                      : _run(() => SelfAttendanceApiService.updateSettings(radiusM: r),
                          okMessage: "Distance set to $r m"),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            "Basement or weak GPS? Use 150 m or more.",
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ]),

        // How attendance is marked
        _sectionTitle("HOW ATTENDANCE IS MARKED"),
        _card(children: const [
          Text(
            "Members scan this QR with the app, inside the gym.",
            style: TextStyle(fontSize: 13.5, height: 1.4),
          ),
          SizedBox(height: 6),
          Text(
            "Member without a phone? Open the member's profile and tap 'Mark Attendance'. It shows as Manual in the attendance list.",
            style: TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textSecondary),
          ),
        ]),
      ],
    );
  }

  Widget _banner(String text, Color color) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(t,
            style: const TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.8)),
      );

  Widget _card({required List<Widget> children}) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 10, offset: Offset(0, 3))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}
