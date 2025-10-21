// RSS 订阅阅读器 Widget 测试
//
// 测试应用的基本功能

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rss_reader/main.dart';

void main() {
  testWidgets('应用启动测试', (WidgetTester tester) async {
    // 构建应用并触发一帧
    await tester.pumpWidget(const MyApp());

    // 验证主页标题是否显示
    expect(find.text('RSS 订阅阅读器'), findsOneWidget);

    // 验证是否有添加按钮
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });
}
