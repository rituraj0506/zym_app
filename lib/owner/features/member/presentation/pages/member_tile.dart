import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../../utils/photo_config.dart';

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

  static const green = Color(0xFF16A34A);
  static const amber = Color(0xFFD97706);
  static const red = Color(0xFFDC2626);
  static const whatsapp = Color(0xFF25D366);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final info = showLastVisit
        ? visitInfo(lastVisit, now)
        : statusInfo(expiryDate, status, now);

    return RepaintBoundary(
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border.withValues(alpha: .7)),
            ),
            child: Column(
              children: [
                // Who, and which plan.
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 4, 10),
                  child: Row(
                    children: [
                      _avatar(),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isNotEmpty ? name : 'Member',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isTablet ? 16 : 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _planLabel(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'More',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _showOptions(context),
                        icon: const Icon(
                          Icons.more_vert_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                // Where the membership stands, and quick contact.
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                  child: Row(
                    children: [
                      Container(
                        height: 8,
                        width: 8,
                        decoration: BoxDecoration(
                          color: info.dot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          info.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: info.text,
                          ),
                        ),
                      ),
                      _contactButton(
                        tooltip: 'Call',
                        onTap: mobNo.isEmpty ? null : _callMember,
                        child: const Icon(
                          Icons.call_outlined,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _contactButton(
                        tooltip: 'WhatsApp',
                        onTap: mobNo.isEmpty ? null : _openWhatsapp,
                        child: const FaIcon(
                          FontAwesomeIcons.whatsapp,
                          size: 18,
                          color: whatsapp,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
          height: 34,
          width: 34,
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

  Widget _avatar() {
    final hasImage = showPhoto(image); // PHOTO: off for now, see photo_config.dart
    final radius = isTablet ? 24.0 : 22.0;
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.primaryLight,
      backgroundImage: hasImage
          ? CachedNetworkImageProvider(
              image.replaceAll('127.0.0.1', '10.0.2.2'),
            )
          : null,
      onBackgroundImageError: hasImage ? (_, _) {} : null,
      child: hasImage
          ? null
          : Text(
              initialsOf(name),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) {
        Widget option(IconData icon, String label, VoidCallback? action) {
          return ListTile(
            leading: Icon(icon, color: AppColors.textPrimary),
            title: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15),
            ),
            onTap: () {
              Navigator.pop(sheet);
              action?.call();
            },
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    height: 4,
                    width: 36,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text(
                    name.isNotEmpty ? name : 'Member',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                option(
                  Icons.person_outline_rounded,
                  'View profile',
                  onViewProfile,
                ),
                option(Icons.edit_outlined, 'Edit member', onEdit),
                if (onDownloadPdf != null)
                  option(
                    Icons.receipt_long_outlined,
                    'Share receipt',
                    onDownloadPdf,
                  ),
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

String initialsOf(String text) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final s = parts.first;
    return s.substring(0, s.length >= 2 ? 2 : 1).toUpperCase();
  }
  return (parts[0][0] + parts[1][0]).toUpperCase();
}
