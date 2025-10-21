import 'package:flutter/material.dart';
import '../services/rss_service.dart';

/// 添加订阅源页面
/// 
/// 让用户输入订阅源的名称和 URL
class AddFeedScreen extends StatefulWidget {
  const AddFeedScreen({super.key});

  @override
  State<AddFeedScreen> createState() => _AddFeedScreenState();
}

class _AddFeedScreenState extends State<AddFeedScreen> {
  // TextEditingController 用于控制文本输入框
  // 可以获取和设置输入框的内容
  final _nameController = TextEditingController();
  final _urlController = TextEditingController();
  final _cookieController = TextEditingController();  // 新增：Cookie 控制器
  
  // GlobalKey 用于访问 Form 的状态
  // 可以验证表单、保存表单等
  final _formKey = GlobalKey<FormState>();
  
  // 是否正在验证
  bool _isValidating = false;

  @override
  void dispose() {
    // 销毁控制器，释放资源
    // dispose() 是组件销毁时调用的方法
    _nameController.dispose();
    _urlController.dispose();
    _cookieController.dispose();  // 新增：销毁 Cookie 控制器
    super.dispose();
  }

  /// 验证并保存订阅源
  Future<void> _saveFeed() async {
    // 验证表单
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isValidating = true;
    });

    try {
      // 尝试获取 RSS Feed 验证 URL 是否有效
      // 传入 cookie（如果有）
      await RssService.fetchRssFeed(
        _urlController.text.trim(),
        cookie: _cookieController.text.trim(),
      );

      // 如果成功，返回结果
      if (mounted) {
        Navigator.pop(context, {
          'name': _nameController.text.trim(),
          'url': _urlController.text.trim(),
          'cookie': _cookieController.text.trim(),  // 返回 cookie
        });
      }
    } catch (e) {
      // 如果失败，显示错误信息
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('添加订阅源'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 说明文字
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '输入 RSS 订阅源的名称和 URL 地址',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // 名称输入框
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: '名称',
                  hintText: '例如：知乎日报',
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
                  hintText: 'https://example.com/rss',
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
                    return '请输入有效的 URL（http:// 或 https://）';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Cookie 输入框（可选）
              TextFormField(
                controller: _cookieController,
                decoration: InputDecoration(
                  labelText: 'Cookie（可选）',
                  hintText: '用于需要认证的 RSS 源',
                  prefixIcon: const Icon(Icons.cookie_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  helperText: '如果 RSS 源需要登录，可以从浏览器复制 Cookie',
                  helperMaxLines: 2,
                ),
                maxLines: 3,
                keyboardType: TextInputType.multiline,
              ),
              const SizedBox(height: 24),

              // 保存按钮
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isValidating ? null : _saveFeed,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isValidating
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          '验证并添加',
                          style: TextStyle(fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: 24),

              // 示例订阅源
              // const Text(
              //   '热门订阅源示例',
              //   style: TextStyle(
              //     fontSize: 18,
              //     fontWeight: FontWeight.bold,
              //   ),
              // ),
              const SizedBox(height: 12),
              
              ...RssService.getDefaultFeeds().map((feed) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const Icon(Icons.rss_feed),
                    title: Text(feed['name']!),
                    subtitle: Text(
                      feed['url']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () {
                        // 使用示例填充表单
                        _nameController.text = feed['name']!;
                        _urlController.text = feed['url']!;
                        _cookieController.text = '';  // 清空 cookie
                      },
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

