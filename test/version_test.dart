// 版本管理单测：flutter test test/version_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../lib/constants/app_version.dart';
import '../lib/l10n/app_strings.dart';

void main() {
  test('版本常量格式正确', () {
    expect(AppVersion.name, '1.1.0');
    expect(AppVersion.build, 2);
    expect(AppVersion.display, 'v1.1.0 (2)');
  });

  test('pubspec 版本号与常量一致（避免界面与安装包版本不符）', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)$', multiLine: true)
        .firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec.yaml 未找到合法 version 行');
    expect(match!.group(1), AppVersion.name);
    expect(int.parse(match.group(2)!), AppVersion.build);
  });

  test('版本文案双语', () {
    expect(S(true).versionLabel, '版本');
    expect(S(false).versionLabel, 'Version');
    expect('${S(true).versionLabel} ${AppVersion.display}', '版本 v1.1.0 (2)');
    expect('${S(false).versionLabel} ${AppVersion.display}', 'Version v1.1.0 (2)');
  });
}
