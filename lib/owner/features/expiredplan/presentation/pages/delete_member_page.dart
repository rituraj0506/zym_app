import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../widgets/ui.dart';
import '../cubit/delete_member_cubit.dart';
import '../cubit/delete_member_state.dart';
import '../cubit/expired_plan_cubit.dart';

/// Asks before a member is removed for good, and says what goes and what stays
/// (as the server does it: DELETE /members/delete).
class DeleteMemberPage extends StatelessWidget {
  final String memberId;
  final String memberName;

  const DeleteMemberPage({super.key, required this.memberId, required this.memberName});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<DeleteMemberCubit, DeleteMemberState>(
      listener: (context, state) {
        if (state is! DeleteMemberSuccess) return;
        showAppMessage(context, state.message);
        context.read<ExpiredPlanCubit>().fetchAll();
        Navigator.pop(context);
      },
      builder: (context, state) {
        final working = state is DeleteMemberLoading;
        final name = memberName.trim().isEmpty ? 'this member' : memberName.trim();
        // Going back halfway would hide whether the member was removed.
        return PopScope(
          canPop: !working,
          child: AppSheet(
            title: 'Remove $name?',
            detail: 'This can\'t be undone.',
            bottom: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (state is DeleteMemberError) ...[
                  AppNote.failed(state.message),
                  const SizedBox(height: AppGap.m),
                ],
                AppButton.danger(
                  'Remove member',
                  busy: working,
                  onPressed: () =>
                      context.read<DeleteMemberCubit>().deleteMember(memberId: memberId),
                ),
                const SizedBox(height: AppGap.s),
                AppButton.soft(
                  'Cancel',
                  wide: true,
                  onPressed: working ? null : () => Navigator.pop(context),
                ),
              ],
            ),
            children: [
              _line(Icons.delete_outline_rounded, AppColors.error,
                  'The member and all their attendance are deleted.'),
              _line(Icons.key_off_outlined, AppColors.error,
                  'Their login is deleted too, unless they are in another gym.'),
              _line(Icons.receipt_long_outlined, AppColors.success,
                  'Their payments stay in your records.'),
            ],
          ),
        );
      },
    );
  }

  Widget _line(IconData icon, Color color, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: AppGap.m),
            Expanded(child: Text(text, style: AppText.body)),
          ],
        ),
      );
}
