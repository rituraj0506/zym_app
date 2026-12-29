import 'dart:io';

import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../widgets/ui.dart';

/// Saves receipt PDF bytes to a temporary file and offers Share / Open.
Future<void> showReceiptFromBytes(BuildContext context, List<int> bytes,
    {String detail = 'Send it to the member or open it on this phone.'}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/receipt_${DateTime.now().millisecondsSinceEpoch}.pdf');
  await file.writeAsBytes(bytes);
  if (!context.mounted) return;
  showReceiptShareSheet(context, file, detail: detail);
}

/// "Receipt ready": share it (WhatsApp or any app) or open the PDF.
void showReceiptShareSheet(BuildContext context, File file, {required String detail}) {
  showAppSheet<void>(
    context,
    builder: (sheet) => AppSheet(
      title: 'Receipt ready',
      detail: detail,
      children: [
        AppButton('Share on WhatsApp or other apps', icon: Icons.share_outlined, onPressed: () {
          Navigator.pop(sheet);
          _share(context, file);
        }),
        const SizedBox(height: AppGap.s),
        AppButton.soft('Open PDF', wide: true, icon: Icons.picture_as_pdf_outlined, onPressed: () {
          Navigator.pop(sheet);
          OpenFile.open(file.path);
        }),
      ],
    ),
  );
}

Future<void> _share(BuildContext context, File file) async {
  try {
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: 'application/pdf', name: 'Gym_Membership_Receipt.pdf'),
        ],
        text: 'Here is your gym membership fee receipt.',
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (e) {
    debugPrint('Error sharing PDF: $e');
    if (context.mounted) {
      showAppMessage(context, 'Could not open sharing. Please try again.', failed: true);
    }
  }
}
