import 'dart:async';

import 'package:flutter/material.dart';
import 'package:zymmanagement/theme/app_colors.dart';

/// What the small bar at the top says about the server.
enum ServerStatus { ok, connecting, unreachable }

/// Follows the requests that are waiting: "connecting" once one has waited
/// [slowAfter], "unreachable" for [showFailureFor] when loading data failed.
class ConnectionStatus {
  static const slowAfter = Duration(seconds: 4);
  static const showFailureFor = Duration(seconds: 4);

  static final status = ValueNotifier(ServerStatus.ok);

  static final _waiting = <Object, Timer>{};
  static final _slow = <Object>{};
  static Timer? _failure;

  static void started(Object request) {
    _waiting.putIfAbsent(
      request,
      () => Timer(slowAfter, () {
        _slow.add(request);
        _failure?.cancel();
        status.value = ServerStatus.connecting;
      }),
    );
  }

  static void finished(Object request, {bool failed = false}) {
    _waiting.remove(request)?.cancel();
    _slow.remove(request);
    if (_slow.isNotEmpty) return;
    if (failed) {
      status.value = ServerStatus.unreachable;
      _failure?.cancel();
      _failure = Timer(showFailureFor, () {
        if (status.value == ServerStatus.unreachable) status.value = ServerStatus.ok;
      });
    } else if (status.value == ServerStatus.connecting) {
      status.value = ServerStatus.ok;
    }
  }
}

/// Puts the status bar above every page. It never blocks a tap.
class ConnectionBar extends StatelessWidget {
  final Widget child;
  const ConnectionBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: SafeArea(
              child: ValueListenableBuilder(
                valueListenable: ConnectionStatus.status,
                builder: (_, status, _) => status == ServerStatus.ok
                    ? const SizedBox.shrink()
                    : Center(child: _pill(status == ServerStatus.connecting)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(bool connecting) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.textPrimary.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (connecting)
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            )
          else
            const Icon(Icons.cloud_off_rounded, size: 16, color: Colors.white),
          const SizedBox(width: 10),
          Text(
            connecting ? "Connecting to the server..." : "Can't reach the server",
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              decoration: TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}
