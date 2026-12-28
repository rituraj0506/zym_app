import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../widgets/ui.dart';

/// One member in the owner's Members list: a compact row with the plan and
/// when it ends, quick Call / WhatsApp, and a menu (profile, edit, receipt).
class MemberTile extends StatelessWidget {
  final String name;
  final String mobNo;
  final String status;
  final String image;
  final String? planName;
  final int? planMonths;
  final DateTime? expiryDate;
  final bool isTablet;
  final VoidCallback? onEdit;
  final VoidCallback? onDownloadPdf;
  final VoidCallback? onTap;
  final VoidCallback? onViewProfile;

  /// When set (Not visiting tab), the second line shows the last visit.
  final DateTime? lastVisit;
  final bool showLastVisit;

  const MemberTile({
    super.key,
    required this.name,
    required this.mobNo,
    required this.status,
    required this.image,
    this.planName,
    this.planMonths,
    this.expiryDate,
    required this.isTablet,
    this.onEdit,
    this.onDownloadPdf,
    this.onTap,
    this.onViewProfile,
    this.lastVisit,
    this.showLastVisit = false,
  });

  static const green = AppColors.success;
  static const amber = AppColors.warning;
  static const red = AppColors.error;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final info = showLastVisit
        ? visitInfo(lastVisit, now)
        : statusInfo(expiryDate, status, now);

    return RepaintBoundary(
      child: AppCard(
        padding: EdgeInsets.zero,
        onTap: onTap,
        child: Column(
          children: [
            // Who, and which plan.
            AppListRow(
              padding: const EdgeInsets.fromLTRB(AppGap.l, AppGap.m, AppGap.xs, AppGap.s),
              leading: InitialsAvatar(name, photo: image, size: isTablet ? 48 : 44),
              title: name.isNotEmpty ? name : 'Member',
              detail: _planLabel(),
              trailing: IconButton(
                tooltip: 'More',
                onPressed: () => _showOptions(context),
                icon: const Icon(Icons.more_vert_rounded,
                    size: 20, color: AppColors.textSecondary),
              ),
            ),
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            // Where the membership stands, and quick contact.
            Padding(
              padding: const EdgeInsets.fromLTRB(AppGap.l, 6, AppGap.s, 6),
              child: Row(
                children: [
                  Container(
                    height: 8,
                    width: 8,
                    decoration: BoxDecoration(color: info.dot, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: AppGap.s),
                  Expanded(
                    child: Text(info.label,
                        style: AppText.detail
                            .copyWith(color: info.text, fontWeight: FontWeight.w600)),
                  ),
                  _contactButton(
                    tooltip: 'Call',
                    onTap: mobNo.isEmpty ? null : _callMember,
                    child: const Icon(Icons.call_outlined, size: 19, color: AppColors.primary),
                  ),
                  const SizedBox(width: AppGap.s),
                  _contactButton(
                    tooltip: 'WhatsApp',
                    onTap: mobNo.isEmpty ? null : _openWhatsapp,
                    child: const FaIcon(FontAwesomeIcons.whatsapp,
                        size: 19, color: AppColors.whatsapp),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _planLabel() {
    final p = planName?.trim() ?? '';
    if (p.isEmpty) return 'No plan';
    final lower = p.toLowerCase();
    final hasLength =
        lower.contains('month') ||
        lower.contains('year') ||
        lower.contains('annual') ||
        lower.contains('quarter');
    if (planMonths != null && planMonths! > 0 && !hasLength) {
      return '$p \u00B7 $planMonths ${planMonths == 1 ? 'month' : 'months'}';
    }
    return p;
  }

  Widget _contactButton({
    required String tooltip,
    required VoidCallback? onTap,
    required Widget child,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          height: 40,
          width: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: Center(
            child: Opacity(opacity: onTap == null ? .35 : 1, child: child),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- actions

  Future<void> _callMember() async {
    final cleanPhone = mobNo.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) return;
    final phoneUri = Uri(scheme: 'tel', path: cleanPhone);
    try {
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
      }
    } catch (e) {
      debugPrint('Error making call: $e');
    }
  }

  Future<void> _openWhatsapp() async {
    final digits = mobNo.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return;
    final phone = digits.length == 10 ? '91$digits' : digits;
    final whatsappUri = Uri.parse('whatsapp://send?phone=$phone');
    final fallbackUri = Uri.parse('https://wa.me/$phone');
    try {
      if (await canLaunchUrl(whatsappUri)) {
        await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(fallbackUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Error launching WhatsApp: $e');
    }
  }

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) {
        Widget option(IconData icon, String label, VoidCallback? action) {
          return ListTile(
            leading: Icon(icon, color: AppColors.textPrimary),
            title: Text(label, style: AppText.body),
            onTap: () {
              Navigator.pop(sheet);
              action?.call();
            },
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppGap.s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppGap.l, 0, AppGap.l, AppGap.s),
                  child: Text(name.isNotEmpty ? name : 'Member', style: AppText.section),
                ),
                option(Icons.person_outline_rounded, 'View profile', onViewProfile),
                option(Icons.edit_outlined, 'Edit member', onEdit),
                if (onDownloadPdf != null)
                  option(Icons.receipt_long_outlined, 'Share receipt', onDownloadPdf),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// A plain sentence about the membership, with a dot colour.
class StatusInfo {
  final String label;
  final Color dot;
  final Color text;
  final bool ended;
  const StatusInfo(this.label, this.dot, this.text, {this.ended = false});
}

/// "29 Oct" this year, "3 Feb 2027" in another year.
String shortDate(DateTime d, DateTime now) => d.year == now.year
    ? DateFormat('d MMM').format(d)
    : DateFormat('d MMM yyyy').format(d);

StatusInfo statusInfo(DateTime? expiry, String status, DateTime now) {
  if (expiry == null) {
    return const StatusInfo(
      'No end date',
      AppColors.hint,
      AppColors.textSecondary,
    );
  }
  final local = expiry.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = day.difference(today).inDays;

  if (diff < 0) {
    return StatusInfo(
      diff == -1 ? 'Expired yesterday' : 'Expired on ${shortDate(local, now)}',
      MemberTile.red,
      MemberTile.red,
      ended: true,
    );
  }
  if (status.trim().toLowerCase() == 'inactive') {
    return const StatusInfo(
      'Inactive',
      AppColors.hint,
      AppColors.textSecondary,
    );
  }
  if (diff == 0) {
    return const StatusInfo('Ends today', MemberTile.amber, MemberTile.amber);
  }
  if (diff == 1) {
    return const StatusInfo(
      'Ends tomorrow',
      MemberTile.amber,
      MemberTile.amber,
    );
  }
  if (diff <= 7) {
    return StatusInfo('Ends in $diff days', MemberTile.amber, MemberTile.amber);
  }
  return StatusInfo(
    'Active till ${shortDate(local, now)}',
    MemberTile.green,
    AppColors.textPrimary,
  );
}

/// Not visiting tab: when the member last came in.
StatusInfo visitInfo(DateTime? lastVisit, DateTime now) {
  if (lastVisit == null) {
    return const StatusInfo(
      'Never checked in',
      MemberTile.amber,
      AppColors.textPrimary,
    );
  }
  final local = lastVisit.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final diff = today.difference(day).inDays;
  if (diff <= 0) {
    return const StatusInfo(
      'Checked in today',
      MemberTile.green,
      AppColors.textPrimary,
    );
  }
  if (diff == 1) {
    return const StatusInfo(
      'Last check-in yesterday',
      MemberTile.amber,
      AppColors.textPrimary,
    );
  }
  return StatusInfo(
    diff <= 30
        ? 'Last check-in $diff days ago'
        : 'Last check-in on ${shortDate(local, now)}',
    MemberTile.amber,
    AppColors.textPrimary,
  );
}

String initialsOf(String text) => InitialsAvatar.of(text);
