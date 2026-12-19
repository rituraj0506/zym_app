import 'package:flutter/material.dart';

import '../../../../../theme/app_colors.dart';
import '../pages/self_scan_page.dart';

/// Big "Scan Gym QR" button on the member home. Calls [onMarked] after a
/// successful check-in / check-out (e.g. to refresh the dashboard).
class SelfScanButton extends StatelessWidget {
  final VoidCallback? onMarked;
  final bool isTablet;

  const SelfScanButton({super.key, this.onMarked, this.isTablet = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final marked = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const SelfScanPage()),
          );
          if (marked == true) onMarked?.call();
        },
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: 18,
            vertical: isTablet ? 22 : 16,
          ),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.gradientStart, AppColors.gradientEnd],
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(color: AppColors.premiumShadow, blurRadius: 16, offset: Offset(0, 6)),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Scan Gym QR",
                      style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 2),
                    Text(
                      "Check in / check out at the gym",
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
