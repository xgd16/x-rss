import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/rss_service.dart';
import '../services/notification_service.dart';
import 'feed_screen.dart';
import 'add_feed_screen.dart';
import 'settings_screen.dart';
import 'edit_feed_screen.dart';

/// 主页面 - 显示订阅源列表
/// 
/// StatefulWidget 是有状态组件
/// 当组件的数据需要改变并重新渲染 UI 时使用
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// HomeScreen 的状态类
/// 
/// State 类用于管理组件的可变状态
class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  // 订阅源列表（改为 dynamic 以支持不同类型的值）
  List<Map<String, dynamic>> _feeds = [];
  
  // 是否正在加载
  bool _isLoading = false;
  
  // 定时器映射表（每个订阅源一个定时器）
  final Map<int, Timer> _timers = {};
  
  // 进度定时器映射表
  final Map<int, Timer> _progressTimers = {};
  
  // 刷新进度映射表（0.0 到 1.0）
  final Map<int, double> _refreshProgress = {};
  
  // 每个订阅源的最后已知文章链接列表（用于检测新内容）
  final Map<int, Set<String>> _lastKnownArticles = {};

  @override
  void initState() {
    super.initState();
    // 初始化通知服务
    NotificationService.initialize();
    // 初始化时从本地存储加载订阅源
    _loadFeeds();
  }
  
  @override
  void dispose() {
    // 清理所有定时器
    for (var timer in _timers.values) {
      timer.cancel();
    }
    for (var timer in _progressTimers.values) {
      timer.cancel();
    }
    super.dispose();
  }

  /// 从本地存储加载订阅源
  /// 
  /// 使用 SharedPreferences 读取保存的订阅源数据
  /// 如果没有保存的数据，则加载默认订阅源
  Future<void> _loadFeeds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final feedsJson = prefs.getString('feeds');
      
      if (feedsJson != null && feedsJson.isNotEmpty) {
        // 从 JSON 字符串恢复订阅源列表
        final List<dynamic> decoded = jsonDecode(feedsJson);
        setState(() {
          _feeds = decoded.map((item) => Map<String, dynamic>.from(item)).toList();
        });
        // 启动自动刷新
        _startAutoRefresh();
      } else {
        // 如果没有保存的数据，加载默认订阅源
        _loadDefaultFeeds();
      }
    } catch (e) {
      // 如果加载失败，使用默认订阅源
      _loadDefaultFeeds();
    }
  }

  /// 保存订阅源到本地存储
  /// 
  /// 将订阅源列表转换为 JSON 字符串并保存
  Future<void> _saveFeeds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final feedsJson = jsonEncode(_feeds);
      await prefs.setString('feeds', feedsJson);
    } catch (e) {
      // 保存失败时显示错误提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('保存失败: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  /// 加载默认订阅源
  void _loadDefaultFeeds() {
    setState(() {
      _feeds = RssService.getDefaultFeeds();
    });
    // 保存默认订阅源
    _saveFeeds();
  }

  /// 添加新的订阅源
  void _addFeed(String name, String url, String cookie) {
    setState(() {
      _feeds.add({
        'name': name,
        'url': url,
        'cookie': cookie,
        'refreshInterval': 0,  // 默认不刷新
        'enableNotification': true,  // 默认启用通知
      });
    });
    // 保存到本地存储
    _saveFeeds();
  }
  
  /// 编辑订阅源
  Future<void> _editFeed(int index) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditFeedScreen(
          feed: _feeds[index],
          index: index,
        ),
      ),
    );

    if (result != null && result is Map<String, dynamic>) {
      setState(() {
        _feeds[index] = result;
      });
      // 保存到本地存储
      _saveFeeds();
      // 重启自动刷新
      _restartAutoRefresh(index);
    }
  }

  /// 删除订阅源
  void _removeFeed(int index) {
    // 取消该订阅源的定时器
    _timers[index]?.cancel();
    _timers.remove(index);
    _progressTimers[index]?.cancel();
    _progressTimers.remove(index);
    _refreshProgress.remove(index);
    
    setState(() {
      _feeds.removeAt(index);
    });
    // 保存到本地存储
    _saveFeeds();
  }
  
  /// 启动所有订阅源的自动刷新
  void _startAutoRefresh() {
    for (int i = 0; i < _feeds.length; i++) {
      _startRefreshTimer(i);
    }
  }
  
  /// 启动单个订阅源的刷新定时器
  void _startRefreshTimer(int index) {
    // 取消旧的定时器
    _timers[index]?.cancel();
    _progressTimers[index]?.cancel();
    
    final feed = _feeds[index];
    final interval = feed['refreshInterval'] as int? ?? 0;
    
    if (interval > 0) {
      // 初始化进度为 0
      _refreshProgress[index] = 0.0;
      
      // 创建进度更新定时器（每 1 秒更新一次，降低 CPU 使用）
      // 从 16ms (60fps) 改为 1000ms (1fps) 大幅降低 CPU 消耗
      _progressTimers[index] = Timer.periodic(const Duration(seconds: 1), (progressTimer) {
        if (!mounted) {
          progressTimer.cancel();
          return;
        }
        
        setState(() {
          final currentProgress = _refreshProgress[index] ?? 0.0;
          // 每秒增加的进度量，使其在 interval 秒内从 0 到 1
          final increment = 1.0 / interval;
          _refreshProgress[index] = (currentProgress + increment).clamp(0.0, 1.0);
        });
      });
      
      // 创建刷新定时器
      _timers[index] = Timer.periodic(Duration(seconds: interval), (timer) {
        _refreshFeed(index);
      });
    } else {
      _refreshProgress[index] = 0.0;
    }
  }
  
  /// 重启单个订阅源的刷新定时器
  void _restartAutoRefresh(int index) {
    _startRefreshTimer(index);
  }
  
  /// 刷新单个订阅源
  Future<void> _refreshFeed(int index) async {
    if (index >= _feeds.length) return;
    
    final feed = _feeds[index];
    final enableNotification = feed['enableNotification'] ?? true;
    
    try {
      // 获取 RSS Feed 数据
      final rssFeed = await RssService.fetchRssFeed(
        feed['url']!,
        cookie: feed['cookie'],
      );
      
      // 获取新文章的链接
      final currentArticles = rssFeed.items.map((item) => item.link).toSet();
      
      // 检测新内容
      if (_lastKnownArticles.containsKey(index)) {
        final lastArticles = _lastKnownArticles[index]!;
        final newArticles = currentArticles.difference(lastArticles);
        
        // 如果有新文章且启用了通知
        if (newArticles.isNotEmpty && enableNotification) {
          // 获取最新的文章标题
          final latestItem = rssFeed.items.first;
          
          // 发送通知
          await NotificationService.sendRssUpdateNotification(
            feedName: feed['name']!,
            newItemsCount: newArticles.length,
            latestTitle: latestItem.title,
          );
        }
      }
      
      // 更新最后已知的文章列表
      _lastKnownArticles[index] = currentArticles;
    } catch (e) {
      // 刷新失败，静默处理
      // 可以选择记录日志或显示小的错误提示
    }
    
    // 重置进度
    setState(() {
      _refreshProgress[index] = 0.0;
    });
  }

  /// 打开添加订阅源对话框
  Future<void> _showAddFeedDialog() async {
    // Navigator.push 用于导航到新页面
    // await 等待页面返回结果
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const AddFeedScreen(),
      ),
    );

    // 如果用户添加了新订阅源
    if (result != null && result is Map<String, String>) {
      _addFeed(
        result['name']!,
        result['url']!,
        result['cookie'] ?? '',  // 如果没有 cookie，使用空字符串
      );
    }
  }

  /// 打开订阅源的文章列表
  Future<void> _openFeed(Map<String, dynamic> feed, int index) async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 获取 RSS Feed 数据，传入 cookie（如果有）
      final rssFeed = await RssService.fetchRssFeed(
        feed['url']!,
        cookie: feed['cookie'],
      );
      
      // 初始化最后已知的文章列表
      if (!_lastKnownArticles.containsKey(index)) {
        _lastKnownArticles[index] = rssFeed.items.map((item) => item.link).toSet();
      }

      // 导航到文章列表页面
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FeedScreen(
              feedName: feed['name']!,
              rssFeed: rssFeed,
            ),
          ),
        );
      }
    } catch (e) {
      // 如果发生错误，显示提示
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('加载失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold 是页面的基本结构
    // 提供了 AppBar、Body、FloatingActionButton 等
    return Scaffold(
      // 顶部应用栏
      appBar: AppBar(
        title: const Text('RSS 订阅阅读器'),
        actions: [
          // 设置按钮
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const SettingsScreen(),
                ),
              );
            },
            tooltip: '设置',
          ),
          // 刷新按钮
          // IconButton(
          //   icon: const Icon(Icons.refresh),
          //   onPressed: _loadDefaultFeeds,
          //   tooltip: '重置为默认订阅源',
          // ),
        ],
      ),

      // 主体内容
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _feeds.isEmpty
              ? _buildEmptyState()
              : _buildFeedList(),

      // 悬浮按钮
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddFeedDialog,
        tooltip: '添加订阅源',
        child: const Icon(Icons.add),
      ),
    );
  }

  /// 构建空状态视图
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.rss_feed,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            '还没有订阅源',
            style: TextStyle(
              fontSize: 20,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '点击右下角的 + 按钮添加',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建订阅源列表
  Widget _buildFeedList() {
    // ListView.builder 用于构建可滚动的列表
    // 只渲染可见的项，性能更好
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _feeds.length,
      itemBuilder: (context, index) {
        final feed = _feeds[index];
        return _buildFeedCard(feed, index);
      },
    );
  }

  /// 构建订阅源卡片
  Widget _buildFeedCard(Map<String, dynamic> feed, int index) {
    final refreshInterval = feed['refreshInterval'] as int? ?? 0;
    final progress = _refreshProgress[index] ?? 0.0;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          InkWell(
            // 点击效果
            onTap: () => _openFeed(feed, index),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  // 图标
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.rss_feed,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  
                  // 标题和 URL
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          feed['name']!,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          feed['url']!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // 显示刷新间隔信息
                        if (refreshInterval > 0) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.update,
                                size: 12,
                                color: Colors.grey[500],
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _getRefreshIntervalText(refreshInterval),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  
                  // 编辑按钮
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _editFeed(index),
                    tooltip: '编辑',
                  ),
                  
                  // 删除按钮
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () {
                      // 显示确认对话框
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('确认删除'),
                          content: Text('确定要删除 "${feed['name']}" 吗？'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('取消'),
                            ),
                            TextButton(
                              onPressed: () {
                                Navigator.pop(context);
                                _removeFeed(index);
                              },
                              child: const Text('删除'),
                            ),
                          ],
                        ),
                      );
                    },
                    tooltip: '删除',
                  ),
                ],
              ),
            ),
          ),
          
          // 刷新进度条
          if (refreshInterval > 0 && progress > 0)
            ClipRRect(
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
              ),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                backgroundColor: Colors.transparent,
              ),
            ),
        ],
      ),
    );
  }
  
  /// 获取刷新间隔显示文本
  String _getRefreshIntervalText(int seconds) {
    if (seconds == 0) return '不刷新';
    if (seconds < 60) return '${seconds}s自动刷新';
    final minutes = seconds ~/ 60;
    return '${minutes}min自动刷新';
  }
}

