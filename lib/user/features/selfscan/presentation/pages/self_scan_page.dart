import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../../network/app_error.dart';
import '../../../../../api_serves/self_attendance_api_service.dart';
import '../../../../../utils/location_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../home/presentation/widgets/milestone_badge.dart';
import '../../scan_voice.dart';
import '../../self_scan_logic.dart';

/// Member scans the attendance QR fixed at the gym. The location is read in
/// parallel with the camera starting, so it is usually ready by the time the QR
/// is in view. Pops `true` after a successful check-in / check-out.
class SelfScanPage extends StatefulWidget {
  const SelfScanPage({super.key});

  @override
  State<SelfScanPage> createState() => _SelfScanPageState();
}

enum _Stage { scanning, checking, success, failed }

class _SelfScanPageState extends State<SelfScanPage> {
  final MobileScannerController _scanner = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  late Future<LocationFix> _fix;
  _Stage _stage = _Stage.scanning;
  bool _busy = false;
  String? _hint;

  // result
  String _title = "";
  String _message = "";
  bool _canRetry = true;
  String? _locationProblem; // LocationProblem.type, for the settings button
  bool _marked = false;
  int? _visits; // how many with this one, after a check-in
  bool _milestone = false;

  @override
  void initState() {
    super.initState();
    _startLocation();
  }

  void _startLocation() {
    _fix = LocationHelper.getFix();
    _fix.ignore(); // errors are handled when the QR is scanned
  }

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy) return;
    final text = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;

    if (!isGymQrText(text)) {
      setState(() => _hint = "That's not the gym's attendance QR.");
      return;
    }

    _busy = true;
    HapticFeedback.selectionClick();
    await _scanner.stop();
    if (!mounted) return;
    setState(() {
      _stage = _Stage.checking;
      _hint = null;
    });

    try {
      final fix = await _fix;
      final res = await SelfAttendanceApiService.selfScan(qr: text!, fix: fix);
      _showSuccess(res);
    } on LocationProblem catch (p) {
      _showFailure("Location needed", p.message, canRetry: true, locationProblem: p.type);
    } catch (e) {
      final err = e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{"message": errorText(e)};
      final t = selfScanErrorText(err);
      _showFailure(t.title, t.message, canRetry: t.canRetry);
    }
  }

  void _showSuccess(Map<String, dynamic> res) {
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    final type = res["type"]?.toString();
    ScanVoice.say(name: res["data"]?["member"]?["name"]?.toString(), checkOut: type == "check-out");
    final att = (res["data"]?["attendance"] as Map?) ?? {};
    final timeIso = type == "check-out" ? att["checkOutTime"] : att["checkInTime"];
    String time = "";
    try {
      time = DateFormat("h:mm a").format(DateTime.parse(timeIso.toString()).toLocal());
    } catch (_) {}

    final visits = res["data"]?["visits"];
    setState(() {
      _visits = visits is Map ? visits["total"] as int? : null;
      _milestone = visits is Map && visits["isMilestone"] == true;
      _marked = true;
      _stage = _Stage.success;
      _title = type == "check-out" ? "Checked out" : "Checked in";
      _message = time.isEmpty ? (res["message"]?.toString() ?? "") : "at $time";
    });
  }

  void _showFailure(String title, String message, {required bool canRetry, String? locationProblem}) {
    if (!mounted) return;
    HapticFeedback.vibrate();
    setState(() {
      _stage = _Stage.failed;
      _title = title;
      _message = message;
      _canRetry = canRetry;
      _locationProblem = locationProblem;
    });
  }

  Future<void> _retry() async {
    if (_locationProblem != null) _startLocation();
    setState(() {
      _stage = _Stage.scanning;
      _locationProblem = null;
      _hint = null;
    });
    _busy = false;
    await _scanner.start();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _stage != _Stage.checking,
      onPopInvokedWithResult: (didPop, _) {},
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: const Text("Scan gym QR",
              style: TextStyle(color: Colors.white)),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _stage == _Stage.checking ? null : () => Navigator.pop(context, _marked),
          ),
        ),
        body: _stage == _Stage.scanning || _stage == _Stage.checking
            ? _scannerView()
            : _resultView(),
      ),
    );
  }

  Widget _scannerView() {
    return Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(controller: _scanner, onDetect: _onDetect),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 3),
              borderRadius: BorderRadius.circular(24),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          bottom: 48,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: _stage == _Stage.checking
                ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                      SizedBox(width: 12),
                      Text("Checking location...", style: TextStyle(color: Colors.white, fontSize: 15)),
                    ],
                  )
                : Text(
                    _hint ?? "Point the camera at the attendance QR at your gym",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _hint == null ? Colors.white : AppColors.warningOnDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _resultView() {
    final ok = _stage == _Stage.success;
    final again = !ok && _canRetry;
    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppGap.xl),
                  child: Column(
                    children: [
                      if (ok && _milestone && _visits != null)
                        _Popping(child: MilestoneBadge(_visits!, earned: true, size: 140))
                      else
                        Icon(
                          ok ? Icons.check_circle_rounded : Icons.error_rounded,
                          size: 88,
                          color: ok ? AppColors.success : AppColors.error,
                        ),
                      const SizedBox(height: AppGap.page),
                      Text(_title, textAlign: TextAlign.center, style: AppText.title),
                      const SizedBox(height: AppGap.s),
                      Text(_message,
                          textAlign: TextAlign.center,
                          style: AppText.body.copyWith(color: AppColors.textSecondary)),
                      if (ok && _visits != null) ...[
                        const SizedBox(height: AppGap.l),
                        Text(
                            _milestone
                                ? 'Visit $_visits: you earned a new badge!'
                                : 'Visit $_visits',
                            textAlign: TextAlign.center,
                            style: AppText.section.copyWith(color: AppColors.primaryDark)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppGap.page, AppGap.s, AppGap.page, AppGap.l),
              child: Column(
                children: [
                  if (!ok && _locationProblem == "denied-forever") ...[
                    const AppButton.soft("Open settings",
                        wide: true, onPressed: LocationHelper.openSettings),
                    const SizedBox(height: AppGap.s),
                  ],
                  if (!ok && _locationProblem == "service-off") ...[
                    const AppButton.soft("Turn on location",
                        wide: true, onPressed: LocationHelper.openLocationSettings),
                    const SizedBox(height: AppGap.s),
                  ],
                  if (again) ...[
                    AppButton("Scan again", onPressed: () => _retry().ignore()),
                    const SizedBox(height: AppGap.s),
                    AppButton.soft("Done", wide: true, onPressed: _close),
                  ] else
                    AppButton("Done", onPressed: _close),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _close() => Navigator.pop(context, _marked);
}

/// A short "pop" when a badge is earned; still for people who turned animations off.
class _Popping extends StatelessWidget {
  final Widget child;
  const _Popping({required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.3, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}
