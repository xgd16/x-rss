import 'package:flutter/material.dart';
import '../models/rss_feed.dart';
import '../models/rss_item.dart';
import '../utils/date_formatter.dart';
import 'article_screen.dart';

/// 文章列表页面
/// 
/// 显示某个 RSS Feed 的所有文章
class FeedScreen extends StatefulWidget {
  final String feedName;
  final RssFeed rssFeed;

  const FeedScreen({
    super.key,
    required this.feedName,
    required this.rssFeed,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  // 缓存格式化后的日期
  final Map<String, String> _cachedDates = {};
  int _timezoneOffset = 8;
  
  @override
  void initState() {
    super.initState();
    _loadTimezoneOffset();
  }
  
  /// 加载时区偏移
  Future<void> _loadTimezoneOffset() async {
    _timezoneOffset = await DateFormatter.getTimezoneOffset();
    setState(() {
      // 清空缓存，重新格式化
      _cachedDates.clear();
    });
  }
  
  /// 格式化日期
  /// 使用 PHP Y-m-d H:i:s 格式
  String _formatDate(String dateString) {
    if (_cachedDates.containsKey(dateString)) {
      return _cachedDates[dateString]!;
    }
    
    // 同步版本的格式化（使用缓存的时区偏移）
    final formatted = DateFormatter.formatDateSync(
      dateString,
      timezoneOffset: _timezoneOffset,
    );
    
    _cachedDates[dateString] = formatted;
    return formatted;
  }

  /// 清理 HTML 标签
  /// RSS 描述中可能包含 HTML 标签，需要清理
  String _cleanHtml(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .trim();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.feedName),
      ),
      body: widget.rssFeed.items.isEmpty
          ? _buildEmptyState()
          : _buildArticleList(context),
    );
  }

  /// 构建空状态
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.article_outlined,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            '暂无文章',
            style: TextStyle(
              fontSize: 20,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建文章列表
  Widget _buildArticleList(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: widget.rssFeed.items.length,
      itemBuilder: (context, index) {
        final item = widget.rssFeed.items[index];
        return _buildArticleCard(context, item);
      },
    );
  }

  /// 构建文章卡片
  Widget _buildArticleCard(BuildContext context, RssItem item) {
    final cleanDescription = _cleanHtml(item.description);
    final hasImage = item.imageUrl != null && item.imageUrl!.isNotEmpty;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          // 导航到文章详情页
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ArticleScreen(item: item),
            ),
          );
        },
        child: hasImage
            ? _buildCardWithImage(context, item, cleanDescription)
            : _buildCardWithoutImage(context, item, cleanDescription),
      ),
    );
  }

  /// 构建带图片的卡片
  Widget _buildCardWithImage(BuildContext context, RssItem item, String cleanDescription) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 左侧缩略图
        ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(12),
            bottomLeft: Radius.circular(12),
          ),
          child: Image.network(
            item.imageUrl!,
            width: 120,
            height: 120,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              // 图片加载失败，显示占位符
              return Container(
                width: 120,
                height: 120,
                color: Colors.grey[300],
                child: Icon(
                  Icons.image_not_supported,
                  color: Colors.grey[500],
                  size: 40,
                ),
              );
            },
            loadingBuilder: (context, child, loadingProgress) {
              if (loadingProgress == null) return child;
              return Container(
                width: 120,
                height: 120,
                color: Colors.grey[200],
                child: Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                        : null,
                    strokeWidth: 2,
                  ),
                ),
              );
            },
          ),
        ),
        
        // 右侧内容
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),

                // 日期
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 12,
                      color: Colors.grey[500],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDate(item.pubDate),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 构建不带图片的卡片
  Widget _buildCardWithoutImage(BuildContext context, RssItem item, String cleanDescription) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题
          Text(
            item.title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),

          // 描述
          if (cleanDescription.isNotEmpty) ...[
            Text(
              cleanDescription,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],

          // 底部信息（日期和作者）
          Row(
            children: [
              Icon(
                Icons.access_time,
                size: 14,
                color: Colors.grey[500],
              ),
              const SizedBox(width: 4),
              Text(
                _formatDate(item.pubDate),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
              if (item.author != null) ...[
                const SizedBox(width: 16),
                Icon(
                  Icons.person_outline,
                  size: 14,
                  color: Colors.grey[500],
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    item.author!,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

