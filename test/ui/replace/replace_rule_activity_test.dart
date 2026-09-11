import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/data/app_database_schema.dart' hide ReplaceRule;
import 'package:legava_flutter/data/dao/replace_rule_dao.dart';
import 'package:legava_flutter/data/entities/replace_rule.dart';
import 'package:legava_flutter/data/repository/replace_rule_repository.dart';
import 'package:legava_flutter/data/repository/repository_providers.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/replace/replace_rule_activity.dart';

import '../../helpers/i18n_test_helper.dart';

/// 本文件是 widget test 的**首次尝试**，目前整体 pending。
///
/// 失败原因：框架在验证阶段抛
/// `A Timer is still pending even after the widget tree was disposed`。
///
/// 已排查并排除的来源：
/// - 页面自身的 Timer/防抖：无
/// - `DragSelectTouchHelper`（含 3 个 Timer.periodic）：`ReplaceRuleActivity` 未使用
/// - `ContentProcessor`（dispose 中调用）：无 Timer
/// - `TextDialog`（1 秒 periodic）：自行 cancel，且测试中未打开
///
/// 剩余嫌疑为 Drift 内部（NativeDatabase 的流查询节流）或测试框架侧，
/// 已尝试在 addTearDown 内「卸载 widget → 反复推进时间 → 关闭数据库」
/// 仍无法清除，判断为周期性 Timer。
///
/// 结论：完整业务页面依赖面过广，不适合作为 widget test 的首个目标。
/// 脚手架应改用纯展示、无数据依赖的组件先跑通，再回头处理本文件。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // testWidgets 的 skip 参数类型为 bool?，不接受说明字符串，
  // 因此原因写在文件头注释里。
  const skipReason = true;

  late AppDatabase db;
  late ReplaceRuleDao dao;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
    db = AppDatabase(NativeDatabase.memory());
    dao = ReplaceRuleDao(db);
  });

  // 注意：这里**不**注册 tearDown。数据库关闭必须与 widget 卸载在同一个
  // addTearDown 内按序执行（见 pumpActivity），分在两处会因执行顺序不可控
  // 而清不掉页面内的 Timer。

  ReplaceRule makeRule(int id, {String name = '规则', String? group}) =>
      ReplaceRule(
        id: id,
        name: '$name-$id',
        group: group,
        pattern: 'old',
        replacement: 'new',
        order: id,
      );

  Future<void> pumpActivity(WidgetTester tester) async {
    addTearDown(() async {
      // 1) 卸载页面，触发 State.dispose（取消订阅 / Timer）
      await tester.pumpWidget(const SizedBox.shrink());
      // 2) 反复推进时间，让已排队的 Timer 有机会触发并被回收
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      // 3) 最后关库，避免 Drift 侧的流/定时器残留
      await db.close();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // 用内存库替换掉默认的全局 appDb 仓储，使测试完全可控
          replaceRuleRepositoryProvider.overrideWithValue(
            ReplaceRuleRepository(dao: dao),
          ),
        ],
        child: const MaterialApp(home: ReplaceRuleActivity()),
      ),
    );
    // 注意：这里**不能**用 pumpAndSettle。加载态会显示
    // CircularProgressIndicator，转圈动画持续调度帧，pumpAndSettle 会一直
    // 等到超时（10 分钟）也等不到"静止"。改用固定次数 pump + 推进时间。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  group('ReplaceRuleActivity', () {
    testWidgets('加载后把数据库中的规则渲染到列表', (tester) async {
      await dao.insertReplaceRule(replaceRulesList: [makeRule(1), makeRule(2), makeRule(3)]);

      await pumpActivity(tester);

      expect(find.text('规则-1'), findsOneWidget);
      expect(find.text('规则-2'), findsOneWidget);
      expect(find.text('规则-3'), findsOneWidget);
    }, skip: skipReason);

    testWidgets('数据库变更后 UI 跟随刷新（防止 watch 被误改成 read）', (tester) async {
      await dao.insertReplaceRule(replaceRulesList: [makeRule(1)]);
      await pumpActivity(tester);
      expect(find.text('规则-1'), findsOneWidget);

      // 在 Widget 已挂载后写入新数据：
      // 若某处把 ref.watch 改成 ref.read，这里将不会被重建，断言失败。
      await dao.insertReplaceRule(replaceRulesList: [makeRule(2)]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('规则-2'), findsOneWidget);
    }, skip: skipReason);

    testWidgets('空数据时正常渲染不报错', (tester) async {
      await pumpActivity(tester);
      expect(tester.takeException(), isNull);
    }, skip: skipReason);
  });
}
