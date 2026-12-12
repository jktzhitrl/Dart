import 'dart:async';

import 'package:darts_tournament_manager/ui/app_settings.dart';
import 'package:darts_tournament_manager/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Vor jedem Test die Darstellung auf schlichte Basiswerte setzen (Standard-Stil).
/// Die App selbst startet auf Geräten ohne gespeicherte Auswahl im Glas-Stil
/// (siehe `AppSettings.defaultGlass`); Tests dafür rufen `resetToDefaults()` auf.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() {
    AppSettings.resetForTests();
    AppColors.apply(AppPalette.green, Brightness.dark);
  });
  await testMain();
}
