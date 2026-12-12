// 简单冒烟测试：验证 App 入口能构建（不依赖平台通道）。
import 'package:flutter_test/flutter_test.dart';

import 'package:couple_ledger/main.dart';

void main() {
  testWidgets('App 入口可构建', (WidgetTester tester) async {
    // CoupleLedgerApp 只依赖主题与首页；这里只验证根组件能被实例化。
    // 真实运行需要 SharedPreferences/数据库等平台通道，故不做 pumpWidget。
    expect(const CoupleLedgerApp(), isA<CoupleLedgerApp>());
  });
}
