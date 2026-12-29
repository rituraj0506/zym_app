import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import 'network/account_pause.dart';
import 'session_end.dart';
import 'utils/support_helper.dart';
import 'widgets/ui.dart';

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
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppGap.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (pause.canRenew)
                    const PausedMessage(
                      title: subscriptionEndedTitle,
                      text: "Your data is safe. Renew with GymFlow support, then tap Try again.",
                    )
                  else
                    PausedMessage(
                      title: pause.message,
                      text: "Your data is safe. Tap Try again once this is sorted out.",
                    ),
                  const SizedBox(height: AppGap.xl),
                  if (pause.canRenew) ...[
                    RenewButton(
                      phone: pause.supportNumber,
                      message: "Hello GymFlow Support, my subscription has expired. I want to renew my plan.",
                    ),
                    const SizedBox(height: AppGap.m),
                  ],
                  AppButton.soft("Try again", wide: true, onPressed: _tryAgain),
                  const SizedBox(height: AppGap.s),
                  TextButton(onPressed: _logOut, child: const Text("Log out")),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const subscriptionEndedTitle = "Your GymFlow subscription has ended";

/// Why the app can't be used now: over the app, and on the login page.
class PausedMessage extends StatelessWidget {
  final String title;
  final String text;
  const PausedMessage({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 72,
          width: 72,
          decoration: const BoxDecoration(color: AppColors.warningBg, shape: BoxShape.circle),
          child: const Icon(Icons.lock_clock_rounded, size: 34, color: AppColors.warning),
        ),
        const SizedBox(height: AppGap.l),
        Semantics(
          header: true,
          child: Text(title, textAlign: TextAlign.center, style: AppText.title),
        ),
        const SizedBox(height: AppGap.s),
        Text(text,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textSecondary)),
      ],
    );
  }
}

/// Asks GymFlow support on WhatsApp for a renewal.
class RenewButton extends StatelessWidget {
  final String? phone;
  final String message;
  final VoidCallback? onPressed;
  const RenewButton({super.key, required this.phone, required this.message, this.onPressed});

  @override
  Widget build(BuildContext context) => AppButton(
        "Renew on WhatsApp",
        iconWidget: const FaIcon(FontAwesomeIcons.whatsapp, size: 20),
        onPressed: () {
          onPressed?.call();
          SupportHelper.openWhatsApp(phone: phone, message: message);
        },
      );
}
