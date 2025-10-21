import 'package:xml/xml.dart';
import 'rss_item.dart';

/// RSS 订阅源数据模型
/// 
/// 这个类代表一个完整的 RSS Feed
/// 包含 Feed 的基本信息和所有文章列表
class RssFeed {
  final String title;          // Feed 标题
  final String link;           // Feed 链接
  final String description;    // Feed 描述
  final List<RssItem> items;   // 文章列表

  // 构造函数
  RssFeed({
    required this.title,
    required this.link,
    required this.description,
    required this.items,
  });

  // 从 XML 文档解析创建 RssFeed 对象
  // 这是一个工厂构造函数，用于从 XML 创建对象
  factory RssFeed.fromXml(XmlDocument document) {
    try {
      // 辅助函数：查找子元素的文本
      String getElementText(XmlElement parent, String tagName) {
        try {
          final element = parent.childElements
              .firstWhere((node) => node.name.local == tagName);
          return element.innerText.trim();
        } catch (e) {
          return '';
        }
      }
      
      // 查找 channel 元素（RSS 的主要内容容器）
      XmlElement channel;
      
      // 先检查是否是 Atom feed
      if (document.rootElement.name.local == 'feed') {
        return RssFeed(
          title: getElementText(document.rootElement, 'title'),
          link: document.rootElement.childElements
              .where((node) => node.name.local == 'link')
              .map((e) => e.getAttribute('href') ?? '')
              .firstWhere((link) => link.isNotEmpty, orElse: () => ''),
          description: getElementText(document.rootElement, 'subtitle'),
          items: document.rootElement.childElements
              .where((node) => node.name.local == 'entry')
              .map((item) => RssItem.fromXml(item))
              .toList(),
        );
      }
      
      // 尝试在 descendants 中查找 channel
      try {
        channel = document.rootElement.descendants
            .whereType<XmlElement>()
            .firstWhere((node) => node.name.local == 'channel');
      } catch (e) {
        // 如果找不到，尝试直接从根元素的子元素中查找
        try {
          channel = document.rootElement.childElements
              .firstWhere((node) => node.name.local == 'channel');
        } catch (e) {
          throw Exception('无法找到有效的 RSS feed 结构（找不到 channel 元素）');
        }
      }
      
      // 提取 Feed 的基本信息
      final title = getElementText(channel, 'title');
      final link = getElementText(channel, 'link');
      final description = getElementText(channel, 'description');
      
      // 提取所有的 item（文章）
      // 遍历 channel 的子元素，找出所有 item 元素
      final items = channel.childElements
          .where((node) => node.name.local == 'item')
          .map((item) {
            try {
              return RssItem.fromXml(item);
            } catch (e) {
              // 如果某个 item 解析失败，跳过它
              return null;
            }
          })
          .whereType<RssItem>()  // 过滤掉 null 值
          .toList();

      return RssFeed(
        title: title.isEmpty ? '未命名订阅源' : title,
        link: link,
        description: description,
        items: items,
      );
    } catch (e) {
      throw Exception('解析 RSS Feed 结构失败: $e');
    }
  }

  @override
  String toString() {
    return 'RssFeed{title: $title, items: ${items.length}}';
  }
}

