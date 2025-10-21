import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'rss_service.dart';
import 'notification_service.dart';

/// 后台服务
/// 
/// 负责在后台定期检查 RSS 订阅源的更新
class BackgroundService {
  static const String taskName = 'rss_check_task';
  static const String uniqueName = 'rss_periodic_check';
  
  /// 初始化后台服务
  static Future<void> initialize() async {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false, // 生产环境设为 false
    );
  }
  
  /// 注册定期任务
  /// 
  /// frequency: 检查间隔（分钟），默认 30 分钟
  static Future<void> registerPeriodicTask({int frequency = 30}) async {
    await Workmanager().registerPeriodicTask(
      uniqueName,
      taskName,
      frequency: Duration(minutes: frequency),
      constraints: Constraints(
        networkType: NetworkType.connected, // 需要网络连接
        requiresBatteryNotLow: false, // 不要求电池电量充足
        requiresCharging: false, // 不要求充电状态
        requiresDeviceIdle: false, // 不要求设备空闲
        requiresStorageNotLow: false, // 不要求存储空间充足
      ),
      initialDelay: Duration(minutes: 5), // 首次延迟 5 分钟执行
    );
    
    print('后台任务已注册，检查间隔: $frequency 分钟');
  }
  
  /// 取消定期任务
  static Future<void> cancelPeriodicTask() async {
    await Workmanager().cancelByUniqueName(uniqueName);
    print('后台任务已取消');
  }
  
  /// 立即执行一次检查任务
  static Future<void> runOneTimeTask() async {
    await Workmanager().registerOneOffTask(
      'rss_check_once',
      taskName,
      constraints: Constraints(
        networkType: NetworkType.connected,
      ),
    );
  }
  
  /// 检查后台任务是否已启用
  static Future<bool> isBackgroundTaskEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('background_task_enabled') ?? false;
  }
  
  /// 设置后台任务开关
  static Future<void> setBackgroundTaskEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('background_task_enabled', enabled);
    
    if (enabled) {
      // 获取刷新间隔设置
      final frequency = prefs.getInt('background_refresh_frequency') ?? 30;
      await registerPeriodicTask(frequency: frequency);
    } else {
      await cancelPeriodicTask();
    }
  }
  
  /// 获取后台刷新频率
  static Future<int> getRefreshFrequency() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('background_refresh_frequency') ?? 30;
  }
  
  /// 设置后台刷新频率
  static Future<void> setRefreshFrequency(int minutes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('background_refresh_frequency', minutes);
    
    // 如果后台任务已启用，重新注册任务
    final enabled = await isBackgroundTaskEnabled();
    if (enabled) {
      await registerPeriodicTask(frequency: minutes);
    }
  }
}

/// 后台任务回调函数
/// 
/// 这个函数在独立的 isolate 中运行，不能访问应用的状态
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    print('后台任务开始执行: $task');
    
    try {
      // 初始化通知服务
      await NotificationService.initialize();
      
      // 检查全局通知开关
      final notificationEnabled = await NotificationService.isNotificationEnabled();
      if (!notificationEnabled) {
        print('通知已禁用，跳过检查');
        return Future.value(true);
      }
      
      // 获取所有订阅源
      final prefs = await SharedPreferences.getInstance();
      final feedsJson = prefs.getString('feeds');
      
      if (feedsJson == null || feedsJson.isEmpty) {
        print('没有订阅源');
        return Future.value(true);
      }
      
      final List<dynamic> feedsList = json.decode(feedsJson);
      print('找到 ${feedsList.length} 个订阅源');
      
      // 获取上次检查的文章ID记录
      final lastCheckedJson = prefs.getString('last_checked_items') ?? '{}';
      final Map<String, dynamic> lastChecked = json.decode(lastCheckedJson);
      final Map<String, dynamic> newLastChecked = {};
      
      // 检查每个订阅源
      for (var feedData in feedsList) {
        try {
          // 跳过未启用通知的订阅源
          if (feedData['enableNotification'] != true) {
            continue;
          }
          
          final feedName = feedData['name'] as String;
          final feedUrl = feedData['url'] as String;
          final cookie = feedData['cookie'] as String?;
          
          print('检查订阅源: $feedName');
          
          // 获取 RSS Feed
          final feed = await RssService.fetchRssFeed(feedUrl, cookie: cookie);
          
          // 获取最新的文章ID
          if (feed.items.isNotEmpty) {
            final latestItemId = feed.items.first.link;
            final lastItemId = lastChecked[feedUrl];
            
            // 记录本次检查的最新文章ID
            newLastChecked[feedUrl] = latestItemId;
            
            // 如果有新文章，发送通知
            if (lastItemId != null && lastItemId != latestItemId) {
              // 计算新文章数量
              int newItemsCount = 0;
              for (var item in feed.items) {
                if (item.link == lastItemId) break;
                newItemsCount++;
              }
              
              if (newItemsCount > 0) {
                print('发现 $newItemsCount 篇新文章');
                await NotificationService.sendRssUpdateNotification(
                  feedName: feedName,
                  newItemsCount: newItemsCount,
                  latestTitle: feed.items.first.title,
                );
              }
            } else if (lastItemId == null) {
              // 首次检查，不发送通知，只记录
              print('首次检查订阅源: $feedName');
            }
          }
        } catch (e) {
          print('检查订阅源失败: $e');
          // 继续检查其他订阅源
        }
      }
      
      // 保存本次检查的结果
      await prefs.setString('last_checked_items', json.encode(newLastChecked));
      
      print('后台任务完成');
      return Future.value(true);
    } catch (e) {
      print('后台任务执行失败: $e');
      return Future.value(false);
    }
  });
}

