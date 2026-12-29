import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';

import '../../../../../owner/models/member_response.dart';
import '../../../../../utils/photo_config.dart'; // PHOTO: off for now
import '../../../../../utils/support_helper.dart';
import '../../../../../widgets/ui.dart';
import '../../../attendance/presentation/widgets/manual_attendance_button.dart';
import '../widgets/new_password_button.dart';
import 'member_tile.dart';

/// "XXXX XXXX 9012": the profile is often open while others look on. The whole
/// number is in Edit member.
String maskedAadhaar(String number) {
  final digits = number.replaceAll(RegExp(r'\s'), '');
  if (digits.isEmpty) return 'Not provided';
  // A number too short to hide anything is not shown at all.
  return digits.length <= 4
      ? 'XXXX'
      : 'XXXX XXXX ${digits.substring(digits.length - 4)}';
}

/// Everything about one member, with Call, WhatsApp and Edit on top.
class MemberProfileSheet extends StatelessWidget {
  final MemberData member;
  final VoidCallback? onEdit;

  const MemberProfileSheet({super.key, required this.member, this.onEdit});

  static void show(BuildContext context, {required MemberData member, VoidCallback? onEdit}) =>
      showAppSheet<void>(context,
          builder: (_) => MemberProfileSheet(member: member, onEdit: onEdit));

  static String _date(DateTime? date, String none) =>
      date == null ? none : DateFormat('d MMM yyyy').format(date.toLocal());

  @override
  Widget build(BuildContext context) {
    final user = member.user;
    final name = [member.name.trim(), user?.name.trim() ?? '', 'Member']
        .firstWhere((n) => n.isNotEmpty);
    final phone =
        [user?.mobNo.trim() ?? '', member.mobNo.trim()].firstWhere((p) => p.isNotEmpty, orElse: () => '');
    final email = user?.email.trim() ?? '';
    final plan = member.plan;
    final (stands, status) = _standing();

    return AppSheet(children: [
      Row(
        children: [
          GestureDetector(
            onTap: showPhoto(member.profilePhoto)
                ? () => _viewFullImage(context, member.profilePhoto, name)
                : null,
            child: InitialsAvatar(name, photo: member.profilePhoto, size: 64),
          ),
          const SizedBox(width: AppGap.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(name, style: AppText.title)),
                const SizedBox(height: 6),
                StatusLabel(stands, status),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: AppGap.page),
      Row(
        children: [
          for (final (i, tile) in [
            ActionTile('Call',
                icon: const Icon(Icons.call_outlined),
                onPressed: phone.isEmpty ? null : () => SupportHelper.callSupport(phone: phone)),
            ActionTile('WhatsApp',
                icon: const FaIcon(FontAwesomeIcons.whatsapp),
                onPressed: phone.isEmpty
                    ? null
                    : () => SupportHelper.openWhatsApp(phone: phone, message: '')),
            if (onEdit != null)
              ActionTile('Edit', icon: const Icon(Icons.edit_outlined), onPressed: () {
                Navigator.pop(context);
                onEdit!();
              }),
          ].indexed) ...[
            if (i > 0) const SizedBox(width: AppGap.s),
            Expanded(child: tile),
          ],
        ],
      ),
      const SizedBox(height: AppGap.s),
      const SectionTitle('Plan'),
      DetailCard([
        if (plan == null)
          const DetailRow('Current plan', 'No plan')
        else ...[
          DetailRow('Current plan', _planName(plan)),
          DetailRow('Price today', NumberFormat.currency(locale: 'en_IN', symbol: '\u20B9', decimalDigits: 0)
                  .format(plan.price)),
        ],
        DetailRow('Member since', _date(member.joiningDate, 'Not known')),
        DetailRow('Ends on', _date(member.expiryDate, 'No end date'),
            color: status == Status.bad ? AppColors.error : AppColors.textPrimary),
      ]),
      const SizedBox(height: AppGap.s),
      const SectionTitle('Contact'),
      DetailCard([
        DetailRow('Mobile number', phone.isEmpty ? 'Not provided' : phone),
        DetailRow('Email', email.isEmpty ? 'Not provided' : email),
        DetailRow('Age', member.age > 0 ? '${member.age} years' : 'Not provided'),
        DetailRow('Aadhaar', maskedAadhaar(member.aadhaarNo)),
      ]),
      const SizedBox(height: AppGap.s),
      const SectionTitle('Attendance'),
      DetailCard([DetailRow('Last visit', _date(member.lastAttendanceDate, 'Never checked in'))]),
      const SizedBox(height: AppGap.m),
      // The owner marks attendance by hand: the member came without a phone.
      ManualAttendanceButton(
        memberId: member.id,
        memberName: name,
        isActive: member.memberStatus.toLowerCase() == 'active',
      ),
      const SizedBox(height: AppGap.s),
      const SectionTitle('Login'),
      NewPasswordButton(memberId: member.id, memberName: name),
    ]);
  }

  /// The same words as in the Members list, which says "Ends" next to the plan.
  (String, Status) _standing() {
    final info = statusInfo(member.expiryDate, member.memberStatus, DateTime.now());
    final label = info.label.startsWith('Ends') ? 'Plan e${info.label.substring(1)}' : info.label;
    return (
      label,
      info.ended
          ? Status.bad
          : info.dot == MemberTile.amber
              ? Status.attention
              : info.dot == MemberTile.green
                  ? Status.good
                  : Status.neutral,
    );
  }

  static String _planName(PlanModel plan) {
    final months = plan.durationInMonths;
    final lower = plan.planName.toLowerCase();
    return months > 0 && !lower.contains('month') && !lower.contains('year')
        ? '${plan.planName} ($months ${months == 1 ? 'month' : 'months'})'
        : plan.planName;
  }

  void _viewFullImage(BuildContext context, String imageUrl, String name) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header with Name and Close button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Full / Zoomable Image
              Flexible(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.contain,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                      errorWidget: (context, url, error) => const Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          size: 60,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "Pinch to zoom",
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
