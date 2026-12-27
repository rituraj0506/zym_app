import 'package:flutter/material.dart';

import 'network/account_pause.dart';
import 'session_end.dart';
import 'theme/app_colors.dart';
import 'utils/support_helper.dart';

/// Covers the whole app while the account is paused. Without it the screens would
/// keep showing saved data, with no reason why nothing works.
class AccountPausedGate extends StatelessWidget {
  final Widget child;
  const AccountPausedGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: AccountPause.current,
      builder: (_, pause, _) => Stack(
        children: [
          // Kept alive, but not reachable by touch or a screen reader.
          ExcludeSemantics(
            excluding: pause != null,
            child: AbsorbPointer(absorbing: pause != null, child: child),
          ),
          if (pause != null) Positioned.fill(child: _PausedPage(pause)),
        ],
      ),
    );
  }
}

class _PausedPage extends StatelessWidget {
  final AccountPause pause;
  const _PausedPage(this.pause);

  /// Loads the app again; if the account is still paused, the next answer says so.
  void _tryAgain() {
    AccountPause.current.value = null;
    appNavigatorKey.currentState?.pushNamedAndRemoveUntil('/splash', (_) => false);
  }

  Future<void> _logOut() => showLoginAfterSessionEnd(message: null);

  @override
  Widget build(BuildContext context) {
    const wide = Size(double.infinity, 52);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.lock_clock_rounded, size: 56, color: AppColors.error),
                const SizedBox(height: 20),
                Text(
                  pause.message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "Your data is safe. Tap Try again once this is sorted out.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 28),
                if (pause.canRenew) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: wide),
                    onPressed: () => SupportHelper.openWhatsApp(
                      phone: pause.supportNumber,
                      message: "Hello GymFlow Support, my subscription has expired. I want to renew my plan.",
                    ),
                    child: const Text("Renew via WhatsApp"),
                  ),
                  const SizedBox(height: 12),
                ],
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: wide),
                  onPressed: _tryAgain,
                  child: const Text("Try again"),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _logOut, child: const Text("Log out")),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
