import 'package:flutter/material.dart';

import '../../../../../widgets/ui.dart';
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
    return SwitchListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppGap.l, vertical: AppGap.xs),
      horizontalTitleGap: AppGap.m,
      secondary: const Icon(Icons.volume_up_outlined, size: 24, color: AppColors.primary),
      title: const Text('Voice on scan', style: AppText.bodyBold),
      subtitle:
          const Text('Says your name when you check in or out', style: AppText.detail),
      value: _on,
      onChanged: (on) {
        setState(() => _on = on);
        ScanVoice.setOn(on);
      },
    );
  }
}
