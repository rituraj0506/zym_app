// Pure helpers for self check-in (kept out of the widgets so they can be tested).

/// Quick check before calling the server: does the scanned text hold a gym
/// attendance QR (`zym:1:<gymId>:<version>:<signature>`)? The server checks the
/// signature; this only avoids a request for a random QR.
bool isGymQrText(String? text) {
  if (text == null || text.length > 500) return false;
  return RegExp(r'zym:1:[a-f0-9]{24}:\d{1,9}:[A-Za-z0-9_-]{22}').hasMatch(text);
}

/// Title + message to show for a failed self check-in, from the server's `type`.
class SelfScanErrorText {
  final String title;
  final String message;

  /// true when scanning again right away may work (so the screen offers it).
  final bool canRetry;

  const SelfScanErrorText(this.title, this.message, {this.canRetry = true});
}

SelfScanErrorText selfScanErrorText(Map<String, dynamic> error) {
  final type = error["type"]?.toString() ?? "unknown";
  final serverMessage = error["message"]?.toString() ?? "Something went wrong";

  switch (type) {
    case "too-far":
      final d = error["distanceM"];
      return SelfScanErrorText(
        "You're not at the gym",
        d is num
            ? "You are ${d.round()} m from the gym. Please scan inside the gym."
            : serverMessage,
      );
    case "invalid-qr":
      return const SelfScanErrorText(
        "Not a gym QR",
        "Please scan the attendance QR fixed at your gym.",
      );
    case "other-gym":
      return const SelfScanErrorText(
        "Wrong gym",
        "This QR belongs to another gym.",
      );
    case "old-qr":
      return const SelfScanErrorText(
        "Old QR",
        "This QR is no longer valid. Please scan the gym's current QR or ask at the desk.",
      );
    case "gym-location-missing":
      return SelfScanErrorText("Self check-in not available", serverMessage,
          canRetry: false);
    case "wait":
      return SelfScanErrorText("Already checked in", serverMessage,
          canRetry: false);
    case "already-completed":
      return const SelfScanErrorText(
        "All done for today",
        "Your check-in and check-out are already marked today.",
        canRetry: false,
      );
    case "gym-closed":
      return SelfScanErrorText("Gym closed", serverMessage, canRetry: false);
    case "rate-limited":
      return SelfScanErrorText("Too many tries", serverMessage, canRetry: false);
    default:
      return SelfScanErrorText("Couldn't mark attendance", serverMessage);
  }
}
