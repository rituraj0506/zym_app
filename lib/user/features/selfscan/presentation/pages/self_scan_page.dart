import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../../network/app_error.dart';
import '../../../../../api_serves/self_attendance_api_service.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../../utils/location_helper.dart';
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
      time = DateFormat("hh:mm a").format(DateTime.parse(timeIso.toString()).toLocal());
    } catch (_) {}

    setState(() {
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
          title: const Text("Scan Gym QR"),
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
    return Container(
      color: Colors.white,
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.error_rounded,
            size: 96,
            color: ok ? AppColors.success : AppColors.error,
          ),
          const SizedBox(height: 20),
          Text(
            _title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Text(
            _message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 32),
          if (!ok && _locationProblem == "denied-forever")
            _button("Open Settings", LocationHelper.openSettings, outlined: true),
          if (!ok && _locationProblem == "service-off")
            _button("Turn on Location", LocationHelper.openLocationSettings, outlined: true),
          if (!ok && _canRetry) _button("Scan Again", _retry),
          _button("Done", () => Navigator.pop(context, _marked), outlined: !ok && _canRetry),
        ],
      ),
    );
  }

  Widget _button(String label, VoidCallback? onTap, {bool outlined = false}) {
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    final child = Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: outlined
            ? OutlinedButton(onPressed: onTap, style: OutlinedButton.styleFrom(shape: shape), child: child)
            : FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(backgroundColor: AppColors.primary, shape: shape),
                child: child,
              ),
      ),
    );
  }
}
