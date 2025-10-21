import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 通知服务
/// 
/// 负责初始化和发送本地通知
class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications = 
      FlutterLocalNotificationsPlugin();
  
  static const String _notificationEnabledKey = 'notification_enabled';
  static bool _isInitialized = false;
  
  /// 初始化通知服务
  static Future<void> initialize() async {
    if (_isInitialized) return;
    
    // Android 初始化设置
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    
    // iOS 初始化设置
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    // macOS 初始化设置
    const macOSSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    // Linux 初始化设置
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: '打开',
    );
    
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
      macOS: macOSSettings,
      linux: linuxSettings,
    );
    
    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
    
    _isInitialized = true;
  }
  
  /// 点击通知时的回调
  static void _onNotificationTapped(NotificationResponse response) {
    // 这里可以处理点击通知后的操作，比如打开特定页面
    // 目前暂时不需要特殊处理
  }
  
  /// 请求通知权限（主要用于 iOS 和 macOS）
  static Future<bool> requestPermission() async {
    if (!_isInitialized) {
      await initialize();
    }
    
    // iOS/macOS 需要请求权限
    final result = await _notifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
    
    // macOS 也需要请求权限
    final macResult = await _notifications
        .resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
    
    return result ?? macResult ?? true;
  }
  
  /// 检查全局通知是否启用
  static Future<bool> isNotificationEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_notificationEnabledKey) ?? true;
  }
  
  /// 设置全局通知开关
  static Future<void> setNotificationEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationEnabledKey, enabled);
  }
  
  /// 发送 RSS 更新通知
  /// 
  /// 参数:
  ///   - feedName: 订阅源名称
  ///   - newItemsCount: 新文章数量
  ///   - latestTitle: 最新文章标题
  static Future<void> sendRssUpdateNotification({
    required String feedName,
    required int newItemsCount,
    required String latestTitle,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }
    
    // 检查全局通知开关
    final isEnabled = await isNotificationEnabled();
    if (!isEnabled) {
      return;
    }
    
    // Android 通知详情
    const androidDetails = AndroidNotificationDetails(
      'rss_updates',
      'RSS 更新',
      channelDescription: 'RSS 订阅源有新内容时的通知',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );
    
    // iOS/macOS 通知详情
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    
    // Linux 通知详情
    const linuxDetails = LinuxNotificationDetails();
    
    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
      macOS: iosDetails,
      linux: linuxDetails,
    );
    
    // 生成唯一的通知 ID（基于订阅源名称的哈希值）
    final notificationId = feedName.hashCode.abs() % 100000;
    
    // 发送通知
    await _notifications.show(
      notificationId,
      '📰 $feedName 有新内容',
      newItemsCount == 1
          ? latestTitle
          : '$latestTitle 等 $newItemsCount 篇新文章',
      notificationDetails,
    );
  }
  
  /// 取消所有通知
  static Future<void> cancelAll() async {
    await _notifications.cancelAll();
  }
  
  /// 取消特定通知
  static Future<void> cancel(int id) async {
    await _notifications.cancel(id);
  }
}

