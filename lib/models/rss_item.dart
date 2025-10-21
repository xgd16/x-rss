import 'package:xml/xml.dart';

/// RSS 文章项数据模型
/// 
/// 这个类代表 RSS Feed 中的一个文章项
/// 在 Flutter 中，我们通常使用类来定义数据结构
class RssItem {
  final String title;        // 文章标题
  final String link;         // 文章链接
  final String description;  // 文章描述
  final String pubDate;      // 发布日期
  final String? author;      // 作者（可选）
  final String? imageUrl;    // 图片 URL（可选）

  // 构造函数
  // 这是 Dart 的简写语法，自动将参数赋值给类属性
  RssItem({
    required this.title,
    required this.link,
    required this.description,
    required this.pubDate,
    this.author,
    this.imageUrl,
  });

  // 从 XML 元素解析创建 RssItem 对象
  // 这是一个工厂构造函数，用于从 XML 创建对象
  factory RssItem.fromXml(XmlElement item) {
    // 辅助函数：从元素中获取子元素的文本
    String getElementText(XmlElement parent, String tagName, {List<String>? alternatives}) {
      try {
        final element = parent.childElements
            .firstWhere((node) => node.name.local == tagName);
        return element.innerText.trim();
      } catch (e) {
        // 如果有备选标签名，尝试查找
        if (alternatives != null) {
          for (final alt in alternatives) {
            try {
              final element = parent.childElements
                  .firstWhere((node) => node.name.local == alt);
              return element.innerText.trim();
            } catch (e) {
              continue;
            }
          }
        }
        return '';
      }
    }
    
    // 提取基本信息
    // 支持 RSS 2.0 和 Atom 格式
    final title = getElementText(item, 'title');
    
    // link 可能是元素或属性
    String link = getElementText(item, 'link');
    if (link.isEmpty) {
      // Atom feed 的 link 是属性
      try {
        final linkElement = item.childElements
            .firstWhere((node) => node.name.local == 'link');
        link = linkElement.getAttribute('href') ?? '';
      } catch (e) {
        link = '';
      }
    }
    
    final description = getElementText(item, 'description', 
        alternatives: ['summary', 'content']);
    
    final pubDate = getElementText(item, 'pubDate',
        alternatives: ['published', 'updated']);
    
    // 尝试获取作者信息
    String author = getElementText(item, 'author',
        alternatives: ['dc:creator', 'creator']);
    
    // Atom 格式的作者可能在 author/name 中
    if (author.isEmpty) {
      try {
        final authorElement = item.childElements
            .firstWhere((node) => node.name.local == 'author');
        final nameElement = authorElement.childElements
            .firstWhere((node) => node.name.local == 'name');
        author = nameElement.innerText.trim();
      } catch (e) {
        // 忽略
      }
    }
    
    final authorValue = author.isEmpty ? null : author;
    
    // 尝试从多个来源获取图片
    final imageUrl = _extractImageUrl(item, description);

    return RssItem(
      title: title.isEmpty ? '无标题' : title,
      link: link,
      description: description,
      pubDate: pubDate,
      author: authorValue,
      imageUrl: imageUrl,
    );
  }
  
  /// 从多个来源提取图片 URL
  /// 
  /// 按优先级尝试以下来源：
  /// 1. media:thumbnail - 专门的缩略图
  /// 2. media:content - 媒体内容
  /// 3. enclosure - 附件（图片类型）
  /// 4. description/content 中的第一张图片
  static String? _extractImageUrl(XmlElement item, String description) {
    // 1. 尝试从 media:thumbnail 获取（最常见的缩略图）
    try {
      final thumbnail = item.childElements.firstWhere(
        (node) => node.name.local == 'thumbnail'
      );
      final url = thumbnail.getAttribute('url');
      if (url != null && url.isNotEmpty) return url;
    } catch (e) {
      // 继续尝试其他方式
    }
    
    // 2. 尝试从 media:content 获取
    try {
      final mediaContent = item.childElements
          .where((node) => node.name.local == 'content')
          .firstWhere((node) {
            final medium = node.getAttribute('medium');
            final type = node.getAttribute('type');
            return (medium == 'image' || (type != null && type.startsWith('image/')));
          });
      final url = mediaContent.getAttribute('url');
      if (url != null && url.isNotEmpty) return url;
    } catch (e) {
      // 继续尝试其他方式
    }
    
    // 3. 尝试从 enclosure 获取（图片类型）
    try {
      final enclosure = item.childElements
          .where((node) => node.name.local == 'enclosure')
          .firstWhere((node) {
            final type = node.getAttribute('type');
            return type != null && type.startsWith('image/');
          });
      final url = enclosure.getAttribute('url');
      if (url != null && url.isNotEmpty) return url;
    } catch (e) {
      // 继续尝试其他方式
    }
    
    // 4. 从 description 或 content:encoded 中提取第一张图片
    try {
      // 查找 content:encoded（可能包含完整的 HTML）
      String content = description;
      try {
        final encoded = item.childElements.firstWhere(
          (node) => node.name.local == 'encoded'
        );
        content = encoded.innerText;
      } catch (e) {
        // 使用 description
      }
      
      // 使用正则表达式提取 img 标签中的 src
      // 先尝试匹配双引号，再尝试单引号
      final imgRegexDouble = RegExp(r'<img[^>]+src="([^"]+)"', caseSensitive: false);
      var match = imgRegexDouble.firstMatch(content);
      
      if (match == null) {
        final imgRegexSingle = RegExp(r"<img[^>]+src='([^']+)'", caseSensitive: false);
        match = imgRegexSingle.firstMatch(content);
      }
      
      if (match != null && match.group(1) != null) {
        final url = match.group(1)!;
        if (url.isNotEmpty && (url.startsWith('http://') || url.startsWith('https://'))) {
          return url;
        }
      }
    } catch (e) {
      // 没有找到图片
    }
    
    return null;
  }

  @override
  String toString() {
    return 'RssItem{title: $title, link: $link, pubDate: $pubDate}';
  }
}
