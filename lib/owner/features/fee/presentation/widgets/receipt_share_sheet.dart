import 'dart:io';

import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../theme/app_colors.dart';

const _whatsapp = Color(0xFF25D366);

/// Saves receipt PDF bytes to a temporary file and offers Share / Open.
Future<void> showReceiptFromBytes(BuildContext context, List<int> bytes) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/receipt_${DateTime.now().millisecondsSinceEpoch}.pdf');
  await file.writeAsBytes(bytes);
  if (!context.mounted) return;
  showReceiptShareSheet(context, file);
}

/// "Receipt ready": share it (WhatsApp or any app) or open the PDF.
void showReceiptShareSheet(BuildContext context, File file) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Icon(Icons.receipt_long_outlined, color: AppColors.primary, size: 26),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Receipt ready',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Send it to the member or open it on this phone.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      final box = context.findRenderObject() as RenderBox?;
                      final rect =
                          box != null ? box.localToGlobal(Offset.zero) & box.size : null;
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [
                            XFile(
                              file.path,
                              mimeType: 'application/pdf',
                              name: 'Gym_Membership_Receipt.pdf',
                            ),
                          ],
                          text: 'Here is your gym membership fee receipt.',
                          sharePositionOrigin: rect,
                        ),
                      );
                    } catch (e) {
                      debugPrint('Error sharing PDF: $e');
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not open sharing. Please try again.'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const FaIcon(FontAwesomeIcons.whatsapp, size: 19),
                  label: const Text(
                    'Share on WhatsApp or other apps',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: _whatsapp,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    OpenFile.open(file.path);
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined,
                      color: AppColors.textPrimary, size: 20),
                  label: const Text(
                    'Open PDF',
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
