import 'dart:io';
import 'package:flutter/material.dart';
import '../utils/date_formatter.dart';
import '../services/notification_service.dart';
import '../services/rss_service.dart';
import '../services/background_service.dart';

/// 设置页面
/// 
/// 提供应用设置功能，包括时区选择
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _currentTimezoneOffset = 8; // 默认东八区
  bool _isLoading = true;
  bool _notificationEnabled = true; // 通知开关
  bool _backgroundTaskEnabled = false; // 后台任务开关
  int _refreshFrequency = 30; // 后台刷新频率（分钟）

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  /// 加载设置
  Future<void> _loadSettings() async {
    final offset = await DateFormatter.getTimezoneOffset();
    final notificationEnabled = await NotificationService.isNotificationEnabled();
    
    // 后台任务功能仅在移动平台支持
    bool backgroundTaskEnabled = false;
    int refreshFrequency = 30;
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        backgroundTaskEnabled = await BackgroundService.isBackgroundTaskEnabled();
        refreshFrequency = await BackgroundService.getRefreshFrequency();
      } catch (e) {
        print('加载后台任务设置失败: $e');
      }
    }
    
    setState(() {
      _currentTimezoneOffset = offset;
      _notificationEnabled = notificationEnabled;
      _backgroundTaskEnabled = backgroundTaskEnabled;
      _refreshFrequency = refreshFrequency;
      _isLoading = false;
    });
  }

  /// 保存时区设置
  Future<void> _saveTimezone(int offset) async {
    await DateFormatter.setTimezoneOffset(offset);
    setState(() {
      _currentTimezoneOffset = offset;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('时区设置已保存'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
  
  /// 网络诊断
  Future<void> _diagnoseNetwork() async {
    final testUrl = 'https://www.baidu.com';
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('正在进行网络诊断...'),
          ],
        ),
      ),
    );
    
    try {
      final result = await RssService.diagnoseNetwork(testUrl);
      
      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框
        
        // 显示诊断结果
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(
                  result['success'] == true ? Icons.check_circle : Icons.error,
                  color: result['success'] == true ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 8),
                const Text('网络诊断结果'),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDiagItem('测试地址', result['url']),
                  _buildDiagItem('主机名', result['host']),
                  if (result['dns_resolved'] == true) ...[
                    _buildDiagItem('DNS 解析', '✓ 成功', isGood: true),
                    _buildDiagItem('IP 地址', result['ip_addresses']?.join(', ') ?? 'N/A'),
                  ] else ...[
                    _buildDiagItem('DNS 解析', '✗ 失败', isGood: false),
                    if (result['dns_error'] != null)
                      _buildDiagItem('DNS 错误', result['dns_error']),
                  ],
                  if (result['http_status'] != null) ...[
                    _buildDiagItem('HTTP 状态', '${result['http_status']}'),
                    _buildDiagItem('响应时间', '${result['response_time_ms']} ms'),
                  ],
                  if (result['error'] != null)
                    _buildDiagItem('错误信息', result['error'], isGood: false),
                  const SizedBox(height: 16),
                  if (result['success'] != true)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '建议：\n'
                        '1. 检查 WiFi 连接是否正常\n'
                        '2. 尝试关闭 WiFi 代理\n'
                        '3. 尝试更换 DNS 服务器\n'
                        '4. 尝试使用移动数据网络',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // 关闭加载对话框
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('诊断失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  /// 构建诊断项
  Widget _buildDiagItem(String label, String value, {bool? isGood}) {
    Color? color;
    if (isGood != null) {
      color = isGood ? Colors.green : Colors.red;
    }
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  /// 切换后台任务开关
  Future<void> _toggleBackgroundTask(bool value) async {
    await BackgroundService.setBackgroundTaskEnabled(value);
    setState(() {
      _backgroundTaskEnabled = value;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(value ? '后台更新已启用' : '后台更新已关闭'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
  
  /// 修改刷新频率
  Future<void> _changeRefreshFrequency() async {
    final frequencies = [15, 30, 60, 120, 240]; // 分钟
    final frequencyNames = ['15分钟', '30分钟', '1小时', '2小时', '4小时'];
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择刷新频率'),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: frequencies.length,
            itemBuilder: (context, index) {
              final frequency = frequencies[index];
              final isSelected = frequency == _refreshFrequency;
              
              return ListTile(
                title: Text(frequencyNames[index]),
                subtitle: Text('每${frequencyNames[index]}检查一次'),
                trailing: isSelected
                    ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                    : null,
                selected: isSelected,
                onTap: () async {
                  await BackgroundService.setRefreshFrequency(frequency);
                  setState(() {
                    _refreshFrequency = frequency;
                  });
                  if (mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('刷新频率已设置为 ${frequencyNames[index]}'),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }
  
  /// 切换通知开关
  Future<void> _toggleNotification(bool value) async {
    if (value) {
      // 启用通知时，请求权限
      final granted = await NotificationService.requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('未获得通知权限'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        return;
      }
    }
    
    await NotificationService.setNotificationEnabled(value);
    setState(() {
      _notificationEnabled = value;
    });
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(value ? '通知已启用' : '通知已关闭'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                // 通知设置部分
                _buildSectionHeader('通知设置'),
                _buildNotificationCard(),
                
                const SizedBox(height: 16),
                
                // 后台任务设置部分（仅在移动平台显示）
                if (Platform.isAndroid || Platform.isIOS) ...[
                  _buildSectionHeader('后台更新'),
                  _buildBackgroundTaskCard(),
                  const SizedBox(height: 16),
                ],
                
                // 时区设置部分
                _buildSectionHeader('时间设置'),
                _buildTimezoneCard(),
                
                const SizedBox(height: 16),
                
                // 高级设置部分
                _buildSectionHeader('高级设置'),
                _buildAdvancedCard(),
                
                const SizedBox(height: 16),
                
                // 关于部分
                _buildSectionHeader('关于'),
                _buildAboutCard(),
              ],
            ),
    );
  }

  /// 构建章节标题
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
  
  /// 获取刷新频率显示文本
  String _getFrequencyText(int minutes) {
    if (minutes < 60) return '$minutes分钟';
    final hours = minutes ~/ 60;
    return '$hours小时';
  }
  
  /// 构建后台任务设置卡片
  Widget _buildBackgroundTaskCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.sync),
            title: const Text('启用后台更新'),
            subtitle: const Text('定期检查 RSS 订阅源的更新'),
            value: _backgroundTaskEnabled,
            onChanged: _toggleBackgroundTask,
          ),
          if (_backgroundTaskEnabled) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('刷新频率'),
              subtitle: Text('当前设置: ${_getFrequencyText(_refreshFrequency)}'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: _changeRefreshFrequency,
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '后台任务会在指定时间间隔自动检查订阅源更新，并发送通知。需要启用通知功能。',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  /// 构建通知设置卡片
  Widget _buildNotificationCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: const Text('启用通知'),
            subtitle: const Text('接收 RSS 订阅更新的系统通知'),
            value: _notificationEnabled,
            onChanged: _toggleNotification,
          ),
          if (_notificationEnabled) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '你可以在编辑订阅源时，为每个订阅源单独设置是否发送通知',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建时区设置卡片
  Widget _buildTimezoneCard() {
    final timezones = DateFormatter.getTimezoneList();
    final currentTimezone = timezones.firstWhere(
      (tz) => tz['offset'] == _currentTimezoneOffset,
      orElse: () => {'name': 'UTC+08:00 北京、上海、香港', 'offset': 8},
    );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.access_time),
            title: const Text('时区设置'),
            subtitle: Text(currentTimezone['name']),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () => _showTimezoneDialog(),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Text(
                //   '时间格式：Y-m-d H:i:s',
                //   style: TextStyle(
                //     fontSize: 12,
                //     color: Colors.grey[600],
                //   ),
                // ),
                // const SizedBox(height: 4),
                Text(
                  '示例：${DateTime.now().toString().substring(0, 19).replaceAll('T', ' ')}',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 显示时区选择对话框
  Future<void> _showTimezoneDialog() async {
    final timezones = DateFormatter.getTimezoneList();
    
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择时区'),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: timezones.length,
            itemBuilder: (context, index) {
              final timezone = timezones[index];
              final isSelected = timezone['offset'] == _currentTimezoneOffset;
              
              return ListTile(
                title: Text(timezone['name']),
                trailing: isSelected
                    ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                    : null,
                selected: isSelected,
                onTap: () {
                  _saveTimezone(timezone['offset']);
                  Navigator.pop(context);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ],
      ),
    );
  }

  /// 构建高级设置卡片
  Widget _buildAdvancedCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.network_check),
            title: const Text('网络诊断'),
            subtitle: const Text('检测网络连接状态'),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: _diagnoseNetwork,
          ),
        ],
      ),
    );
  }

  /// 构建关于卡片
  Widget _buildAboutCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('关于应用'),
            subtitle: const Text('RSS 订阅阅读器 v1.0.0'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.description_outlined),
            title: const Text('应用说明'),
            subtitle: const Text('一个跨平台的 RSS 订阅和阅读应用'),
          ),
        ],
      ),
    );
  }
}

