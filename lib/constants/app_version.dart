/// 应用版本统一管理（单一数据源）。
///
/// 版本号规则：
/// - [name] 是对外展示的语义化版本：主版本.次版本.修订号
/// - [build] 是构建号，每次发版递增，对应 pubspec.yaml 里 `version` 的 `+` 后部分
/// - 修改版本时，只需改 pubspec.yaml 的 `version: X.Y.Z+B`，并保证这里的
///   [name]/[build] 与之一致（有测试校验两者一致）。
///
/// Android 的 versionName / versionCode 由 Gradle 直接读取 pubspec.yaml，
/// 界面展示则读取本文件，两处保持一致即可。
class AppVersion {
  const AppVersion._();

  /// 展示版本，如 1.1.0
  static const String name = '1.1.0';

  /// 构建号，每次发版 +1
  static const int build = 2;

  /// 完整展示文案，如 v1.1.0 (2)
  static String get display => 'v$name ($build)';
}
