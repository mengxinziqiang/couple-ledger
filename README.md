# 情侣账本（couple_ledger）

一款给情侣两人用的安卓记账 App：**各记各的花销，同一 WiFi 或热点下自动合账**。不需要注册账号，不需要服务器，账单只存在两个人自己的手机里。

> 一句话设计原则：谁花的钱谁记，只记自己的支出，避免两个人重复记账；对方的账单可读不可改。

---

## 一、它解决什么问题

情侣在一起常有"钱花哪了说不清"的问题。市面记账 App 要么只给一个人用，要么走账号+云端，配置麻烦、数据是别人托管的。这个 App 的做法是：

- 两人各自在自己手机上记账，只记**自己**花的钱。
- 面对面配对一次后，两台手机在同一 WiFi（或个人热点）下会自动同步。
- 你能看到对方的账单和统计，但**改不了**对方的账单。
- 无需账号、无需公网服务器、数据留在本地。

---

## 二、功能一览

| 功能 | 说明 |
|---|---|
| 记一笔 | 金额、分类、日期、备注；预设情侣款 emoji 头像 |
| 账单明细 | 按"全部 / 我 / TA"筛选，支持预设时间段（周/月/季/年）和自选日期区间 |
| 统计 | 分类占比、两人支出对比，同样支持预设与自选时间段 |
| 面对面配对 | 6 位配对码 + UDP 广播发现，不用手输 IP；也支持个人热点场景 |
| 自动同步 | 配对后，任一方新增/修改/删除账单或换头像，双方自动同步 |
| 头像同步 | 账单始终显示最新头像，历史快照不会残留 |
| 配对检测 | 每 20 秒心跳探测，一方离线约 1 分钟后自动断开，且不会弹超时错误 |
| 双语 | 界面、日期、日期选择器随系统语言自动切中文/英文 |
| 上次同步时间 | 同步页显示最近一次成功同步的相对时间 |

---

## 三、技术栈

- **框架**：Flutter 3.50.2 / Dart 3.14.2，Material 3
- **状态管理**：Provider
- **本地存储**：SQLite（`sqflite`）+ `shared_preferences`
- **同步**：`shelf` 内置 HTTP 服务 + `http` 客户端，UDP 广播发现，Android `MulticastLock`
- **国际化**：`flutter_localizations` + `intl`，跟随系统 locale
- **测试**：`flutter_test` 纯 Dart 协议/逻辑测试

### 同步是怎么工作的（大白话）

1. 两台手机连同一个 WiFi（或一方开热点给另一方）。
2. 一方"创建配对"，生成 6 位配对码并在局域网内广播；另一方输入配对码加入。
3. 配对成功后双方记下对方 IP，配对码广播随即停止。
4. 之后任何改动（记账、改账、删账、换头像）都自动把账单推给对方；对方收到后界面实时刷新。
5. 账单用 UUID + 时间戳去重，冲突时取最新；删除用墓碑标记，避免被旧数据"复活"。
6. 心跳定时探测，确认对方长期离线后自动解除配对。

> 说明：同步依赖双方面对面在同一网络、且 App 处于前台；这是无账号、无公网服务器方案的固有限制。

---

## 四、目录结构

```
lib/
  main.dart                    应用入口、系统语言跟随、首页挂载
  models/bill.dart             账单模型与 JSON 序列化（同步用）
  db/bill_database.dart        SQLite 建表、迁移、增删改查
  providers/bill_provider.dart 状态中枢：账单、头像、配对、自动同步、统计
  services/sync_service.dart   HTTP 服务、UDP 发现、配对协议、同步合并
  pages/
    home_page.dart             首页总览
    add_bill_page.dart         记账 / 编辑入口
    bill_list_page.dart        明细与编辑页
    stats_page.dart            统计页
    sync_page.dart             配对与同步页
    avatar_picker_sheet.dart   情侣款 emoji 头像选择
  widgets/period_selector.dart 共用的时间段选择器
  utils/date_range.dart        时间段计算与文案
  l10n/app_strings.dart        中英双语文案与分类翻译
test/                          协议、日期、本地化、在线检测单元测试
.github/workflows/build-apk.yml 云端自动打包配置
android/                       Android 原生配置（WiFi 锁、明文 HTTP 权限）
```

---

## 五、本地开发与打包

### 环境要求

- Flutter SDK 3.50.2（Dart 3.14.2）
- Android SDK Platform 36 + JDK 17（打 Android 包需要）
- 真机两台用于双机同步验证

### 常用命令

```bash
flutter pub get          # 拉依赖
flutter analyze          # 静态检查
flutter test             # 跑单元测试
flutter run              # 连接真机调试
flutter build apk --release   # 打安卓安装包
```

产物位置：`build/app/outputs/flutter-apk/app-release.apk`

### 云端自动打包

仓库已配置 GitHub Actions：把代码推送到 `main` 分支，云端会自动编译 APK 并作为 Artifact 保留 90 天。详细步骤见 [云端打包说明.md](./云端打包说明.md)。

---

## 六、版本与路线

当前为 **V1.0**，已覆盖：记账、明细、统计、面对面配对、自动同步、头像、双语、心跳检测。

后续可考虑（未实现）：

- V2：上传自定义头像、Excel/CSV 导出、 recurring 固定支出
- V3：小程序只读查看端、云端备份（可选）、多人家庭账本

> 关于 iOS / 微信小程序移植的工作量评估，见项目外的评估记录；核心约束是小程序沙箱不支持局域网 P2P，需改为云端同步 + 微信账号。

---

## 七、已知边界

- 同步只在双方 App 前台、同一局域网时有效；不支持公网远程同步。
- 未做应用商店上架签名，APK 为 release 未正式签名包，仅用于直接安装。
- 旧版本客户端不返回头像字段，已做兼容忽略；建议双方安装同一版本。
