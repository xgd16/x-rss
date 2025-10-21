import 'package:flutter/material.dart';
import '../services/rss_service.dart';

/// 编辑订阅源页面
/// 
/// 允许用户修改订阅源信息和设置刷新间隔
class EditFeedScreen extends StatefulWidget {
  final Map<String, dynamic> feed;
  final int index;

  const EditFeedScreen({
    super.key,
    required this.feed,
    required this.index,
  });

  @override
  State<EditFeedScreen> createState() => _EditFeedScreenState();
}

class _EditFeedScreenState extends State<EditFeedScreen> {
  // 文本控制器
  late final TextEditingController _nameController;
  late final TextEditingController _urlController;
  late final TextEditingController _cookieController;
  
  // 表单验证
  final _formKey = GlobalKey<FormState>();
  
  // 刷新间隔（秒）
  late int _refreshInterval;
  
  // 是否启用通知
  late bool _enableNotification;
  
  // 是否正在验证
  bool _isValidating = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.feed['name']);
    _urlController = TextEditingController(text: widget.feed['url']);
    _cookieController = TextEditingController(text: widget.feed['cookie'] ?? '');
    _refreshInterval = widget.feed['refreshInterval'] ?? 0; // 0 表示不刷新
    _enableNotification = widget.feed['enableNotification'] ?? true; // 默认启用
  }

  @override
  void dispose() {
    _nameController.dispose();
    _urlController.dispose();
    _cookieController.dispose();
    super.dispose();
  }

  /// 保存修改
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isValidating = true;
    });

    try {
      // 验证 URL 是否有效
      await RssService.fetchRssFeed(
        _urlController.text.trim(),
        cookie: _cookieController.text.trim(),
      );

      // 返回修改后的数据
      if (mounted) {
        Navigator.pop(context, {
          'name': _nameController.text.trim(),
          'url': _urlController.text.trim(),
          'cookie': _cookieController.text.trim(),
          'refreshInterval': _refreshInterval,
          'enableNotification': _enableNotification,
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('验证失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isValidating = false;
        });
      }
    }
  }

  /// 获取刷新间隔显示文本
  String _getRefreshIntervalText(int seconds) {
    if (seconds == 0) return '不刷新';
    if (seconds < 60) return '$seconds 秒';
    final minutes = seconds ~/ 60;
    return '$minutes 分钟';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('编辑订阅源'),
        actions: [
          TextButton(
            onPressed: _isValidating ? null : _save,
            child: const Text('保存', style: TextStyle(fontSize: 16)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 基本信息
              _buildSectionTitle('基本信息'),
              const SizedBox(height: 8),
              
              // 名称输入框
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: '名称',
                  prefixIcon: const Icon(Icons.label_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '请输入订阅源名称';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // URL 输入框
              TextFormField(
                controller: _urlController,
                decoration: InputDecoration(
                  labelText: 'RSS URL',
                  prefixIcon: const Icon(Icons.link),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                keyboardType: TextInputType.url,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return '请输入 RSS URL';
                  }
                  if (!RssService.isValidRssUrl(value.trim())) {
                    return '请输入有效的 URL';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Cookie 输入框
              TextFormField(
                controller: _cookieController,
                decoration: InputDecoration(
                  labelText: 'Cookie（可选）',
                  prefixIcon: const Icon(Icons.cookie_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
              
              const SizedBox(height: 32),

              // 刷新设置
              _buildSectionTitle('自动刷新设置'),
              const SizedBox(height: 8),
              
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.refresh),
                      title: const Text('刷新间隔'),
                      subtitle: Text(_getRefreshIntervalText(_refreshInterval)),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: _showRefreshIntervalDialog,
                    ),
                    if (_refreshInterval > 0) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '应用将每 ${_getRefreshIntervalText(_refreshInterval)} 自动获取最新内容',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 16),
              
              // 通知设置
              _buildSectionTitle('通知设置'),
              const SizedBox(height: 8),
              
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_outlined),
                      title: const Text('启用通知'),
                      subtitle: _refreshInterval > 0
                          ? const Text('检测到新内容时发送通知')
                          : const Text('需要先启用自动刷新'),
                      value: _enableNotification && _refreshInterval > 0,
                      onChanged: _refreshInterval > 0
                          ? (value) {
                              setState(() {
                                _enableNotification = value;
                              });
                            }
                          : null,
                    ),
                    if (_enableNotification && _refreshInterval > 0) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: Colors.grey[600]),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '仅在全局通知开关启用时生效，可在设置中调整',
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
              ),
              
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建章节标题
  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }

  /// 显示刷新间隔选择对话框
  Future<void> _showRefreshIntervalDialog() async {
    final intervals = [
      {'label': '不刷新', 'seconds': 0},
      {'label': '3 秒', 'seconds': 3},
      {'label': '5 秒', 'seconds': 5},
      {'label': '10 秒', 'seconds': 10},
      {'label': '30 秒', 'seconds': 30},
      {'label': '1 分钟', 'seconds': 60},
      {'label': '2 分钟', 'seconds': 120},
      {'label': '5 分钟', 'seconds': 300},
      {'label': '10 分钟', 'seconds': 600},
      {'label': '30 分钟', 'seconds': 1800},
      {'label': '1 小时', 'seconds': 3600},
      {'label': '2 小时', 'seconds': 7200},
      {'label': '3 小时', 'seconds': 10800},
      {'label': '4 小时', 'seconds': 14400},
      {'label': '5 小时', 'seconds': 18000},
      {'label': '6 小时', 'seconds': 21600},
      {'label': '7 小时', 'seconds': 25200},
      {'label': '8 小时', 'seconds': 28800},
      {'label': '9 小时', 'seconds': 32400},
      {'label': '10 小时', 'seconds': 36000},
    ];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('选择刷新间隔'),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: intervals.length,
            itemBuilder: (context, index) {
              final interval = intervals[index];
              final isSelected = interval['seconds'] == _refreshInterval;
              
              return ListTile(
                title: Text(interval['label'] as String),
                trailing: isSelected
                    ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                    : null,
                selected: isSelected,
                onTap: () {
                  setState(() {
                    _refreshInterval = interval['seconds'] as int;
                  });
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
}

