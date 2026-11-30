// Layout regression test: every page at phone, tablet and desktop sizes with worst-case data must render without
// RenderFlex overflow or other layout errors. Set SCREENSHOTS_DIR to also write PNGs for visual review.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lineguard_mes/core/api/models.dart';
import 'package:lineguard_mes/features/login/login_page.dart';
import 'package:lineguard_mes/ui/home_shell.dart';
import 'package:lineguard_mes/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fakes.dart';

const sizes = <String, Size>{
  'phone-360': Size(360, 740),
  'phone-390': Size(390, 844),
  'phone-430': Size(430, 932),
  'tablet-portrait-768': Size(768, 1024),
  'tablet-portrait-820': Size(820, 1180),
  'tablet-landscape-1024': Size(1024, 768),
  'tablet-landscape-1194': Size(1194, 834),
  'desktop-1280': Size(1280, 720),
  'desktop-1366': Size(1366, 768),
  'desktop-1440': Size(1440, 900),
  'desktop-1920': Size(1920, 1080),
};

const pages = <String, UserRole>{
  'Dashboard': UserRole.Supervisor,
  'QC': UserRole.Supervisor,
  'Weighing': UserRole.Supervisor,
  'Alarms': UserRole.Supervisor,
  'Downtime': UserRole.Supervisor,
  'Reports': UserRole.Supervisor,
  'Audit': UserRole.Supervisor,
  'Admin': UserRole.Admin,
};

final _shots = Platform.environment['SCREENSHOTS_DIR'];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('all pages render without overflow at every size', (tester) async {
    await tester.runAsync(loadFonts);
    final problems = <String>[];

    Future<void> render(String name, Widget app, Size size, {Future<void> Function()? interact}) async {
      final errors = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (d) {
        final where = RegExp(r'package:lineguard_mes/[^\s:]+:\d+').allMatches(d.toString()).map((m) => m.group(0)).toSet().join(', ');
        errors.add('${d.exceptionAsString().split('\n').first} @ $where');
      };
      try {
        await tester.binding.setSurfaceSize(size);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: key, child: app));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 150));
        }
        if (interact != null) {
          await interact();
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 150));
          }
        }
        // Squeezed text: a long label crushed into a very narrow box (e.g. a ListTile title next to wide trailing widgets).
        void visit(RenderObject o) {
          if (o is RenderParagraph && o.hasSize) {
            final text = o.text.toPlainText().trim();
            if (o.size.width < 60 && text.length > 16) {
              errors.add('Squeezed text "${text.length > 32 ? text.substring(0, 32) : text}" (${o.size.width.toStringAsFixed(0)} px wide)');
            }
          }
          o.visitChildren(visit);
        }
        for (final v in tester.binding.renderViews) {
          v.visitChildren(visit);
        }

        if (_shots != null) {
          await tester.runAsync(() async {
            final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$_shots/$name.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
      } finally {
        FlutterError.onError = previous;
      }
      for (final e in errors.toSet()) {
        problems.add('$name: $e');
      }
    }

    Widget app(UserRole role, Widget home, {bool idle = false}) => ProviderScope(
          key: UniqueKey(),
          overrides: idle ? idleOverridesFor(role) : overridesFor(role),
          child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: home),
        );

    for (final s in sizes.entries) {
      await render('login-${s.key}', app(UserRole.Supervisor, const LoginPage()), s.value);
      for (final p in pages.entries) {
        await render('${p.key.toLowerCase()}-${s.key}', app(p.value, HomeShell(initialPage: p.key)), s.value);
      }
      await render('dashboard-idle-${s.key}', app(UserRole.Admin, const HomeShell(initialPage: 'Dashboard'), idle: true), s.value);
      // Detail panes with a selection.
      await render('qc-form-${s.key}', app(UserRole.QcInspector, const HomeShell(initialPage: 'QC')), s.value, interact: () async {
        await tester.tap(find.text('LOT-20261130-L01-0004').first);
      });
      await render('weighing-panel-${s.key}', app(UserRole.Supervisor, const HomeShell(initialPage: 'Weighing')), s.value, interact: () async {
        await tester.tap(find.textContaining('PO-20261130-0009').first);
      });
    }

    await tester.binding.setSurfaceSize(null);
    expect(problems, isEmpty, reason: problems.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
