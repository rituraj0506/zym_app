import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../api_serves/self_attendance_api_service.dart';
import '../../../../../utils/location_helper.dart';
import '../../../../../widgets/ui.dart';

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

  void _snack(String text, {required bool ok}) => showAppMessage(context, text, failed: !ok);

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
    final ok = await confirmDialog(
      context,
      title: "Save gym location?",
      text: "Stand inside the gym when you save this.\n\n"
          "GPS accuracy now: about $acc m."
          "${acc > 50 ? "\nThat's weak. Go near the entrance or a window and try again for a better spot." : ""}",
      yes: "Save",
    );
    if (!ok) return;

    await _run(
      () => SelfAttendanceApiService.updateSettings(lat: fix.lat, lng: fix.lng),
      okMessage: "Gym location saved",
    );
  }

  Future<void> _rotate() async {
    final ok = await confirmDialog(
      context,
      title: "Make a new QR?",
      warning: "The current QR stops working at once, including every printed copy.",
      text: "Use this if a photo of the QR was shared. Print the new QR and replace the old one.",
      yes: "Make new QR",
      danger: true,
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
      appBar: AppBar(title: const Text("Check-in QR")),
      body: _data == null
          ? (_loadError == null ? const LoadingView() : ErrorView(_loadError!, onRetry: _load))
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
    final hasLocation = d["location"] is Map;
    final radius = (d["radiusM"] as num?)?.toInt() ?? 150;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.xl),
          children: [
            if (!hasLocation) ...[
              const AppNote(
                "Members can check in with this QR once the gym's location is saved. "
                "You find it below the QR.",
                title: "Set the gym location",
                status: Status.attention,
                icon: Icons.location_off_outlined,
              ),
              const SizedBox(height: AppGap.m),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RepaintBoundary(key: _qrKey, child: _qrCard(d)),
                  const SizedBox(height: AppGap.m),
                  AppButton("Share or print", icon: Icons.share_outlined, onPressed: _shareQr),
                  const SizedBox(height: AppGap.s),
                  AppButton.soft("New QR", wide: true, icon: Icons.autorenew_rounded,
                      onPressed: () {
                    _rotate();
                  }),
                ],
              ),
            ),
            const SizedBox(height: AppGap.s),
            const SectionTitle("Gym location"),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: hasLocation
                        ? const StatusLabel("Location saved", Status.good)
                        : const StatusLabel("Not set yet", Status.attention),
                  ),
                  const SizedBox(height: AppGap.s),
                  const Text(
                    "Stand inside the gym and tap the button. A scan counts only within the distance below.",
                    style: AppText.detail,
                  ),
                  const SizedBox(height: AppGap.m),
                  AppButton.soft(
                    hasLocation ? "Update to my current location" : "Set gym location here",
                    wide: true,
                    icon: Icons.my_location_rounded,
                    onPressed: () {
                      _setLocationHere();
                    },
                  ),
                  const SizedBox(height: AppGap.l),
                  FieldLabel(
                    "Allowed distance",
                    help: "Basement or weak GPS? Use 150 m or more.",
                    child: AppChips<int>(
                      options: [for (final r in radiusChoices) (r, "$r m")],
                      selected: radius,
                      onChanged: (r) => _run(
                          () => SelfAttendanceApiService.updateSettings(radiusM: r),
                          okMessage: "Distance set to $r m"),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppGap.s),
            const SectionTitle("How attendance is marked"),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Members scan this QR with the app, inside the gym.",
                      style: AppText.body),
                  const SizedBox(height: AppGap.s),
                  const Text(
                    "Member without a phone? Open the member's profile and tap 'Mark Attendance'. It shows as Manual in the attendance list.",
                    style: AppText.detail,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What is shared and printed: black on white.
  Widget _qrCard(Map<String, dynamic> d) => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(AppGap.m),
        child: Column(children: [
          Text(
            d["gymName"]?.toString() ?? "",
            textAlign: TextAlign.center,
            style: AppText.title.copyWith(color: Colors.black),
          ),
          const SizedBox(height: AppGap.xs),
          Text("Scan with the GymFlow app to check in",
              textAlign: TextAlign.center,
              style: AppText.detail.copyWith(color: Colors.black87)),
          const SizedBox(height: AppGap.m),
          QrImageView(
            data: d["qr"].toString(),
            version: QrVersions.auto,
            size: 230,
            backgroundColor: Colors.white,
          ),
          Text("QR v${d["qrVersion"]}", style: AppText.small),
        ]),
      );
}
