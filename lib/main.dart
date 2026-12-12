import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'l10n/app_strings.dart';
import 'providers/bill_provider.dart';
import 'pages/home_page.dart';

/// 应用入口。
/// 启动前做三件事：初始化 Flutter 绑定、给本机生成一个固定身份标识、初始化账单数据。
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 本机身份标识：第一次安装时生成，之后一直复用。
  // 同步时靠它判断某笔账单是不是「我」记的，对方记的账单在界面上只读。
  final prefs = await SharedPreferences.getInstance();
  String? ownerKey = prefs.getString('owner_key');
  if (ownerKey == null || ownerKey.isEmpty) {
    ownerKey = const Uuid().v4();
    await prefs.setString('owner_key', ownerKey);
  }

  final provider = BillProvider();
  await provider.init(ownerKey);

  runApp(
    ChangeNotifierProvider.value(
      value: provider,
      child: const CoupleLedgerApp(),
    ),
  );
}

/// 根组件：主题 + 首页。
class CoupleLedgerApp extends StatelessWidget {
  const CoupleLedgerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.current.appName,
      debugShowCheckedModeBanner: false,
      // 不指定 locale：自动跟随系统语言；系统语言变化时 MaterialApp 自行重建。
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('zh'), Locale('en')],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE8768A)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
