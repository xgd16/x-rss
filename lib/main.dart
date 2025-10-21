import 'dart:io';
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'services/notification_service.dart';
import 'services/background_service.dart';

/// 应用程序入口点
/// 
/// main() 函数是 Dart 程序的入口
/// runApp() 函数用于启动 Flutter 应用
void main() async {
  // 确保 Flutter 绑定已初始化
  WidgetsFlutterBinding.ensureInitialized();
  
  // 初始化通知服务
  await NotificationService.initialize();
  
  // 初始化后台服务（仅在 Android 和 iOS 上）
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      await BackgroundService.initialize();
      
      // 如果后台任务已启用，注册任务
      final isEnabled = await BackgroundService.isBackgroundTaskEnabled();
      if (isEnabled) {
        final frequency = await BackgroundService.getRefreshFrequency();
        await BackgroundService.registerPeriodicTask(frequency: frequency);
      }
    } catch (e) {
      print('后台服务初始化失败: $e');
    }
  }
  
  runApp(const MyApp());
}

/// 应用程序根组件
/// 
/// StatelessWidget 是无状态组件
/// 当组件的数据不需要改变时使用
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // MaterialApp 是 Material Design 风格应用的根组件
    return MaterialApp(
      title: 'RSS 订阅阅读器',
      
      // 主题配置
      theme: ThemeData(
        // 使用 Material 3 设计
        useMaterial3: true,
        
        // 颜色主题
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.light,
        ),
        
        // AppBar 样式
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        
        // Card 样式
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      
      // 深色主题
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      
      // 主题模式（跟随系统）
      themeMode: ThemeMode.system,
      
      // 首页
      home: const HomeScreen(),
      
      // 隐藏调试标签
      debugShowCheckedModeBanner: false,
    );
  }
}
