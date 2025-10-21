import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/rss_item.dart';
import '../utils/date_formatter.dart';

/// 文章详情页面
/// 
/// 显示单篇文章的详细信息
class ArticleScreen extends StatelessWidget {
  final RssItem item;

  const ArticleScreen({
    super.key,
    required this.item,
  });

  /// 清理 HTML 标签
  String _cleanHtml(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .trim();
  }

  /// 在浏览器中打开链接
  /// 
  /// url_launcher 包提供了打开外部链接的功能
  Future<void> _launchUrl(BuildContext context) async {
    try {
      final url = Uri.parse(item.link);
      print('尝试打开链接: $url');
      
      // canLaunchUrl 检查是否可以打开 URL
      final canLaunch = await canLaunchUrl(url);
      print('canLaunchUrl 结果: $canLaunch');
      
      if (!canLaunch) {
        throw '设备不支持打开此链接';
      }
      
      // launchUrl 打开 URL
      final launched = await launchUrl(
        url,
        mode: LaunchMode.externalApplication, // 在外部浏览器打开
      );
      
      print('launchUrl 结果: $launched');
      
      if (!launched) {
        throw '打开链接失败，请检查是否安装了浏览器应用';
      }
    } catch (e, stackTrace) {
      print('打开链接失败: $e');
      print('堆栈跟踪: $stackTrace');
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('打开链接失败: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: '复制链接',
              onPressed: () {
                // 这里可以添加复制到剪贴板的功能
              },
            ),
          ),
        );
      }
    }
  }

  /// 分享文章（这里简化为复制链接）
  void _shareArticle(BuildContext context) {
    // 在实际应用中，可以使用 share_plus 包来实现分享功能
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('链接: ${item.link}'),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: '确定',
          onPressed: () {},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cleanDescription = _cleanHtml(item.description);
    // 使用同步方式格式化日期（使用系统时区）
    final formattedDate = DateFormatter.formatDateSync(item.pubDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('文章详情'),
        actions: [
          // 分享按钮
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => _shareArticle(context),
            tooltip: '分享',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 如果有图片，显示图片
            if (item.imageUrl != null)
              Image.network(
                item.imageUrl!,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  // 如果图片加载失败，显示占位符
                  return Container(
                    width: double.infinity,
                    height: 200,
                    color: Colors.grey[300],
                    child: Icon(
                      Icons.image_not_supported,
                      size: 50,
                      color: Colors.grey[500],
                    ),
                  );
                },
              ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 12),

              // 元信息（日期和作者）
              Row(
                children: [
                  Icon(
                    Icons.access_time,
                    size: 16,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Text(
                    formattedDate,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                      if (item.author != null) ...[
                        const SizedBox(width: 16),
                        Icon(
                          Icons.person_outline,
                          size: 16,
                          color: Colors.grey[600],
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.author!,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 分隔线
                  Divider(color: Colors.grey[300]),
                  const SizedBox(height: 20),

                  // 内容
                  Text(
                    cleanDescription,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 32),

                  // 在浏览器中查看按钮
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _launchUrl(context),
                      icon: const Icon(Icons.open_in_browser),
                      label: const Text('在浏览器中查看完整文章'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

