import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// GymFlow's logo with its name, on the splash and the login page.
class Brand extends StatelessWidget {
  final double logo;
  const Brand({super.key, this.logo = 88});

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.main),
            child: Image.asset('asset/gymflow_logo.png',
                height: logo, width: logo, fit: BoxFit.cover, excludeFromSemantics: true),
          ),
          const SizedBox(height: AppGap.l),
          const Text.rich(
            TextSpan(text: 'Gym', children: [
              TextSpan(text: 'Flow', style: TextStyle(color: AppColors.primary)),
            ]),
            style: AppText.number,
          ),
          const Text('Smart gym management',
              textAlign: TextAlign.center, style: AppText.detail),
        ],
      ),
    );
  }
}
