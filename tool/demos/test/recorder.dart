import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where to write the frames. Without it the scenarios are ordinary tests.
final String? _out = Platform.environment['RECORD_DIR'];

const _frame = Duration(milliseconds: 1000 ~/ 15);

/// Drives an app and, if `RECORD_DIR` is set, saves what it shows.
class Recorder {
  Recorder(this.tester, this.name);

  final WidgetTester tester;
  final String name;

  final _boundary = GlobalKey();
  final _touch = ValueNotifier<Offset?>(null);
  int _frames = 0;

  Future<void> open(Widget app, {Size size = const Size(390, 720)}) async {
    tester.view
      ..physicalSize = size * 2
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    // Always, because the boxes that tests draw as text take more room.
    await _loadFonts();
    if (_out != null) debugDisableShadows = false;
    await tester.pumpWidget(
      RepaintBoundary(
        key: _boundary,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [app, _Touch(_touch)]),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  /// Lets [time] pass.
  Future<void> wait(int milliseconds) async {
    for (var t = 0; t < milliseconds; t += _frame.inMilliseconds) {
      await tester.pump(_frame);
      if (_out != null) await _save();
    }
  }

  Future<void> tap(Finder finder) async {
    final position = tester.getCenter(finder);
    _touch.value = position;
    await tester.tapAt(position);
    await wait(130);
    _touch.value = null;
    await wait(130);
  }

  /// Types [text] into every field of [finders], one letter at a time.
  Future<void> type(
    List<Finder> finders,
    String text, {
    String after = '',
    int letterTime = 130,
  }) async {
    for (var i = 1; i <= text.length; i++) {
      for (final finder in finders) {
        await tester.enterText(finder, after + text.substring(0, i));
      }
      await wait(letterTime);
    }
  }

  /// Ends the recording. Must be called before the test ends.
  Future<void> close() async {
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  Future<void> _save() async {
    final boundary =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final file = File(
      '$_out/$name/${(_frames++).toString().padLeft(4, '0')}.png',
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      file.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  static bool _fontsLoaded = false;

  /// Tests draw text as boxes unless real fonts are loaded.
  Future<void> _loadFonts() async {
    if (_fontsLoaded) return;
    _fontsLoaded = true;
    final cache = '${Platform.environment['FLUTTER_ROOT']}'
        '/bin/cache/artifacts/material_fonts';
    await tester.runAsync(() async {
      for (final MapEntry(key: family, value: files) in {
        'Roboto': [
          for (final w in ['Regular', 'Medium', 'Bold']) '$cache/Roboto-$w.ttf',
        ],
        'MaterialIcons': ['$cache/MaterialIcons-Regular.otf'],
        'monospace': [
          Platform.environment['RECORD_MONO_FONT'] ??
              '$cache/Roboto-Regular.ttf',
        ],
      }.entries) {
        final loader = FontLoader(family);
        for (final file in files) {
          loader.addFont(
            File(file).readAsBytes().then(ByteData.sublistView),
          );
        }
        await loader.load();
      }
    });
  }
}

/// Shows where the finger is.
class _Touch extends StatelessWidget {
  const _Touch(this.position);

  final ValueNotifier<Offset?> position;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: position,
        builder: (_, position, __) => position == null
            ? const SizedBox()
            : Positioned(
                left: position.dx - 20,
                top: position.dy - 20,
                child: IgnorePointer(
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black26,
                      border: Border.all(color: Colors.white70, width: 2),
                    ),
                  ),
                ),
              ),
      );
}
