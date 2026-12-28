// Renders a screen to a PNG with real fonts, so a design can be looked at without a
// phone. Only runs when SCREENSHOT_DIR is set:
//   SCREENSHOT_DIR=<folder> flutter test test/screens/
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final String? screenshotDir = Platform.environment['SCREENSHOT_DIR'];

/// The app's font, and from the Flutter SDK Roboto
/// and the Material icons.
Future<void> loadRealFonts() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? r'C:\flutter';
  final dir = '$sdk/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.view((await File('$dir/$name').readAsBytes()).buffer);

  final manrope = FontLoader('Manrope');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    manrope.addFont(File('asset/fonts/Manrope-$w.ttf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  }
  await manrope.load();

  for (final family in ['Roboto']) {
    final loader = FontLoader(family);
    for (final f in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
      loader.addFont(read(f));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')..addFont(read('materialicons-regular.otf'));
  await icons.load();

  // Font Awesome (WhatsApp icon), from the pub cache if it is there.
  final pub = Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache';
  final fa = Directory('$pub/hosted/pub.dev/font_awesome_flutter-11.0.0/lib/fonts');
  if (fa.existsSync()) {
    for (final (family, file) in [
      ('FontAwesomeBrands', 'Font-Awesome-7-Brands-Regular-400.otf'),
      ('FontAwesomeSolid', 'Font-Awesome-7-Free-Solid-900.otf'),
    ]) {
      final bytes = await File('${fa.path}/$file').readAsBytes();
      final loader = FontLoader('packages/font_awesome_flutter/$family')
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  }
}

/// Phone-sized surface (390 × 844 logical px).
void usePhoneSize(WidgetTester t, {Size size = const Size(390, 844)}) {
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Saves what is inside [boundaryKey] to SCREENSHOT_DIR/name.png.
Future<void> savePng(WidgetTester t, GlobalKey boundaryKey, String name) async {
  final dir = screenshotDir;
  if (dir == null) return;
  await t.runAsync(() async {
    final boundary = boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(dir).create(recursive: true);
    await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
  });
}
