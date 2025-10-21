import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 日期格式化工具类
/// 
/// 提供统一的日期格式化功能，支持时区设置
class DateFormatter {
  // PHP 格式：Y-m-d H:i:s
  static const String defaultFormat = 'yyyy-MM-dd HH:mm:ss';
  static const String defaultTimezone = 'Asia/Shanghai';
  
  // SharedPreferences 存储键
  static const String _timezoneKey = 'timezone_offset';
  
  /// 格式化日期为 Y-m-d H:i:s 格式
  /// 
  /// 参数：
  ///   - dateString: RSS 日期字符串
  ///   
  /// 返回：
  ///   - 格式化后的日期字符串（Y-m-d H:i:s）
  static Future<String> formatDate(String dateString) async {
    if (dateString.isEmpty) return '';
    
    try {
      // 解析日期
      DateTime date;
      try {
        // RFC 822 格式（RSS 2.0 常用）
        date = DateFormat('EEE, dd MMM yyyy HH:mm:ss Z').parse(dateString);
      } catch (e) {
        try {
          // ISO 8601 格式
          date = DateTime.parse(dateString);
        } catch (e) {
          return dateString;
        }
      }
      
      // 应用时区偏移
      final timezoneOffset = await getTimezoneOffset();
      final adjustedDate = date.add(Duration(hours: timezoneOffset));
      
      // 返回 Y-m-d H:i:s 格式
      return DateFormat(defaultFormat).format(adjustedDate);
    } catch (e) {
      return dateString;
    }
  }
  
  /// 格式化日期为 Y-m-d H:i:s 格式（同步版本）
  /// 
  /// 使用默认时区偏移（用于无法使用 async 的场景）
  static String formatDateSync(String dateString, {int timezoneOffset = 8}) {
    if (dateString.isEmpty) return '';
    
    try {
      // 解析日期
      DateTime date;
      try {
        // RFC 822 格式（RSS 2.0 常用）
        date = DateFormat('EEE, dd MMM yyyy HH:mm:ss Z').parse(dateString);
      } catch (e) {
        try {
          // ISO 8601 格式
          date = DateTime.parse(dateString);
        } catch (e) {
          return dateString;
        }
      }
      
      // 应用时区偏移
      final adjustedDate = date.add(Duration(hours: timezoneOffset));
      
      // 返回 Y-m-d H:i:s 格式
      return DateFormat(defaultFormat).format(adjustedDate);
    } catch (e) {
      return dateString;
    }
  }
  
  /// 获取当前时区偏移（相对于 UTC）
  /// 
  /// 返回：
  ///   - 时区偏移小时数（例如：东八区返回 8）
  static Future<int> getTimezoneOffset() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_timezoneKey) ?? 8; // 默认东八区
    } catch (e) {
      return 8;
    }
  }
  
  /// 设置时区偏移
  /// 
  /// 参数：
  ///   - offset: 时区偏移小时数（例如：东八区传入 8）
  static Future<void> setTimezoneOffset(int offset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_timezoneKey, offset);
    } catch (e) {
      // 保存失败，忽略错误
    }
  }
  
  /// 获取时区偏移（同步版本）
  static int getTimezoneOffsetSync() {
    // 返回系统当前时区
    return DateTime.now().timeZoneOffset.inHours;
  }
  
  /// 常用时区列表
  static List<Map<String, dynamic>> getTimezoneList() {
    return [
      {'name': 'UTC-12:00 贝克岛', 'offset': -12},
      {'name': 'UTC-11:00 中途岛', 'offset': -11},
      {'name': 'UTC-10:00 夏威夷', 'offset': -10},
      {'name': 'UTC-09:00 阿拉斯加', 'offset': -9},
      {'name': 'UTC-08:00 太平洋时间（美国和加拿大）', 'offset': -8},
      {'name': 'UTC-07:00 山地时间（美国和加拿大）', 'offset': -7},
      {'name': 'UTC-06:00 中部时间（美国和加拿大）', 'offset': -6},
      {'name': 'UTC-05:00 东部时间（美国和加拿大）', 'offset': -5},
      {'name': 'UTC-04:00 大西洋时间（加拿大）', 'offset': -4},
      {'name': 'UTC-03:00 巴西利亚', 'offset': -3},
      {'name': 'UTC-02:00 大西洋中部', 'offset': -2},
      {'name': 'UTC-01:00 亚速尔群岛', 'offset': -1},
      {'name': 'UTC+00:00 伦敦、都柏林', 'offset': 0},
      {'name': 'UTC+01:00 巴黎、柏林', 'offset': 1},
      {'name': 'UTC+02:00 开罗、雅典', 'offset': 2},
      {'name': 'UTC+03:00 莫斯科、伊斯坦布尔', 'offset': 3},
      {'name': 'UTC+04:00 迪拜、阿布扎比', 'offset': 4},
      {'name': 'UTC+05:00 伊斯兰堡、喀拉蚩', 'offset': 5},
      {'name': 'UTC+05:30 新德里、孟买', 'offset': 5}, // 实际是 5.5，简化为 5
      {'name': 'UTC+06:00 达卡、阿拉木图', 'offset': 6},
      {'name': 'UTC+07:00 曼谷、雅加达', 'offset': 7},
      {'name': 'UTC+08:00 北京、上海、香港', 'offset': 8},
      {'name': 'UTC+09:00 东京、首尔', 'offset': 9},
      {'name': 'UTC+10:00 悉尼、墨尔本', 'offset': 10},
      {'name': 'UTC+11:00 所罗门群岛', 'offset': 11},
      {'name': 'UTC+12:00 奥克兰、惠灵顿', 'offset': 12},
    ];
  }
}

