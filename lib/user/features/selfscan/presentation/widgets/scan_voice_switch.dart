import 'package:flutter/material.dart';

import '../../scan_voice.dart';

/// "Voice on scan" row in the member's Profile.
class ScanVoiceSwitch extends StatefulWidget {
  const ScanVoiceSwitch({super.key});

  @override
  State<ScanVoiceSwitch> createState() => _ScanVoiceSwitchState();
}

class _ScanVoiceSwitchState extends State<ScanVoiceSwitch> {
  bool _on = true;

  @override
  void initState() {
    super.initState();
    ScanVoice.isOn().then((on) {
      if (mounted) setState(() => _on = on);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        secondary: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFEDE9FE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.volume_up_rounded, color: Color(0xFF6C63FF), size: 22),
        ),
        title: const Text(
          "Voice on scan",
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
        ),
        subtitle: const Text(
          "Says your name when you check in or out",
          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
        value: _on,
        onChanged: (on) {
          setState(() => _on = on);
          ScanVoice.setOn(on);
        },
      ),
    );
  }
}
