import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:xml/xml.dart';
import '../models/rss_feed.dart';

/// RSS 解析服务
/// 
/// 这个类负责从网络获取 RSS 内容并解析
/// 在 Flutter 中，我们通常将业务逻辑分离到 Service 类中
class RssService {
  /// 创建一个配置好的 HTTP 客户端
  /// 使用更宽松的网络配置，解决某些网络环境下的连接问题
  static http.Client _createHttpClient() {
    final httpClient = HttpClient();
    
    // 配置 HTTP 客户端
    httpClient.connectionTimeout = const Duration(seconds: 30);
    httpClient.idleTimeout = const Duration(seconds: 30);
    
    // 允许不安全的 HTTPS 连接（用于调试）
    // 注意：生产环境应该移除这个配置
    httpClient.badCertificateCallback = (X509Certificate cert, String host, int port) {
      // 可以添加日志来查看证书问题
      print('证书验证 - Host: $host, Port: $port');
      return true; // 暂时信任所有证书
    };
    
    // 自动重定向
    httpClient.autoUncompress = true;
    httpClient.maxConnectionsPerHost = 5;
    
    // 尝试使用自定义的 DNS 解析来绕过某些网络问题
    // 这可以解决某些 WiFi 环境下的 DNS 问题
    httpClient.findProxy = (uri) {
      // 不使用代理
      return 'DIRECT';
    };
    
    return IOClient(httpClient);
  }
  
  /// 预解析 DNS，尝试解决 WiFi 网络下的连接问题
  static Future<String> _resolveHost(String host) async {
    try {
      print('开始解析主机: $host');
      final addresses = await InternetAddress.lookup(host);
      if (addresses.isNotEmpty) {
        // 优先使用 IPv4 地址
        final ipv4 = addresses.firstWhere(
          (addr) => addr.type == InternetAddressType.IPv4,
          orElse: () => addresses.first,
        );
        print('DNS 解析成功: $host -> ${ipv4.address}');
        return ipv4.address;
      }
    } catch (e) {
      print('DNS 解析失败: $e');
    }
    return host;
  }

  /// 从 URL 获取并解析 RSS Feed
  /// 
  /// 参数:
  ///   - url: RSS Feed 的 URL 地址
  ///   - cookie: 可选的 Cookie 字符串，用于需要认证的 RSS 源
  /// 
  /// 返回:
  ///   - Future: 异步返回解析后的 RssFeed 对象
  /// 
  /// 抛出:
  ///   - Exception: 当网络请求失败或 XML 解析失败时
  static Future<RssFeed> fetchRssFeed(String url, {String? cookie}) async {
    // 创建自定义 HTTP 客户端
    final client = _createHttpClient();
    
    try {
      print('开始请求 RSS: $url');
      
      // 解析 URL
      final uri = Uri.parse(url);
      final originalHost = uri.host;
      
      // 步骤 1: 预解析 DNS（用于检查网络连通性，但不用于实际请求）
      // 对于 HTTPS，我们不能使用 IP 地址，因为会导致 SSL 握手失败
      try {
        await _resolveHost(originalHost);
        print('DNS 解析检查通过');
      } catch (e) {
        print('DNS 解析失败: $e');
        // 即使DNS解析失败，也继续尝试请求（可能有其他DNS服务器可用）
      }
      
      // 直接使用原始 URL（不替换为 IP 地址）
      final requestUri = uri;
      print('请求 URI: $requestUri');
      
      // 步骤 2: 发送 HTTP GET 请求获取 RSS 内容
      // 添加 HTTP 头部，模拟浏览器访问，避免被服务器拒绝（403 错误）
      final headers = {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
        'Accept': 'application/rss+xml, application/xml, text/xml, */*',
        'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
        'Accept-Encoding': 'gzip, deflate, br',
        'Connection': 'keep-alive',
        'Cache-Control': 'no-cache',
        'Pragma': 'no-cache',
      };
      
      // 如果提供了 cookie，添加到请求头中
      if (cookie != null && cookie.isNotEmpty) {
        headers['Cookie'] = cookie;
      }
      
      // 添加超时设置，防止长时间等待
      final response = await client.get(
        requestUri,
        headers: headers,
      ).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('请求超时：网络连接缓慢或服务器无响应');
        },
      );
      
      print('请求完成，状态码: ${response.statusCode}');
      
      // 步骤 3: 检查 HTTP 响应状态码
      // 200 表示请求成功
      if (response.statusCode == 200) {
        // 步骤 4: 使用UTF-8显式解码响应内容
        // 这样可以避免字符编码问题导致的乱码
        String xmlContent;
        try {
          // 首先尝试使用UTF-8解码
          xmlContent = utf8.decode(response.bodyBytes);
        } catch (e) {
          // 如果UTF-8解码失败，尝试使用Latin1（ISO-8859-1）
          try {
            xmlContent = latin1.decode(response.bodyBytes);
          } catch (e) {
            // 如果都失败，使用默认的response.body
            xmlContent = response.body;
          }
        }
        
        // 步骤 5: 解析 XML 文档
        // XmlDocument.parse() 将字符串解析为 XML 文档对象
        final document = XmlDocument.parse(xmlContent);

        // 步骤 6: 使用我们的数据模型从 XML 创建 RssFeed 对象
        return RssFeed.fromXml(document);
      } else {
        // 如果状态码不是 200，抛出异常
        throw Exception('无法加载 RSS Feed: HTTP ${response.statusCode}');
      }
    } on SocketException catch (e) {
      // 网络连接错误
      print('Socket 异常: ${e.message}, osError: ${e.osError}');
      throw Exception('网络连接失败: ${e.message}\n'
          '请检查:\n'
          '1. WiFi 或移动网络是否正常连接\n'
          '2. 该网站是否可访问\n'
          '3. 防火墙或网络代理设置\n'
          '原始错误: ${e.osError}');
    } on HttpException catch (e) {
      // HTTP 协议错误
      print('HTTP 异常: ${e.message}');
      throw Exception('HTTP 请求失败: ${e.message}');
    } on FormatException catch (e) {
      // XML 格式错误
      print('格式异常: ${e.message}');
      throw Exception('RSS 格式错误: ${e.message}');
    } catch (e) {
      // 捕获并重新抛出异常，添加更多上下文信息
      print('未知错误: $e');
      throw Exception('解析 RSS Feed 失败: $e');
    } finally {
      // 关闭客户端，释放资源
      client.close();
    }
  }

  /// 验证 RSS Feed URL 是否有效
  /// 
  /// 这是一个简单的验证方法，实际使用中可以更复杂
  static bool isValidRssUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https');
    } catch (e) {
      return false;
    }
  }

  /// 测试网络连接
  /// 
  /// 尝试连接到指定的 URL 并返回诊断信息
  static Future<Map<String, dynamic>> diagnoseNetwork(String url) async {
    final result = <String, dynamic>{
      'url': url,
      'timestamp': DateTime.now().toString(),
    };
    
    final client = _createHttpClient();
    
    try {
      print('开始网络诊断: $url');
      
      final uri = Uri.parse(url);
      result['host'] = uri.host;
      result['port'] = uri.port;
      result['scheme'] = uri.scheme;
      
      // 尝试 DNS 解析
      try {
        final addresses = await InternetAddress.lookup(uri.host);
        result['dns_resolved'] = true;
        result['ip_addresses'] = addresses.map((e) => e.address).toList();
        print('DNS 解析成功: ${result['ip_addresses']}');
      } catch (e) {
        result['dns_resolved'] = false;
        result['dns_error'] = e.toString();
        print('DNS 解析失败: $e');
      }
      
      // 尝试 HTTP 请求
      final headers = {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36',
        'Accept': '*/*',
      };
      
      final stopwatch = Stopwatch()..start();
      final response = await client.get(uri, headers: headers).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw Exception('连接超时'),
      );
      stopwatch.stop();
      
      result['http_status'] = response.statusCode;
      result['response_time_ms'] = stopwatch.elapsedMilliseconds;
      result['content_length'] = response.contentLength;
      result['success'] = response.statusCode == 200;
      
      print('HTTP 请求成功: ${response.statusCode}, 耗时: ${stopwatch.elapsedMilliseconds}ms');
    } catch (e) {
      result['success'] = false;
      result['error'] = e.toString();
      print('网络诊断失败: $e');
    } finally {
      client.close();
    }
    
    return result;
  }

  /// 预定义的一些热门 RSS 订阅源
  /// 
  /// 这些是一些常见的 RSS 源，可以用来测试
  static List<Map<String, dynamic>> getDefaultFeeds() {
    return [
      // {
      //   'name': 'BBC News',
      //   'url': 'https://feeds.bbci.co.uk/news/rss.xml',
      //   'cookie': '',
      //   'refreshInterval': 0,
      //   'enableNotification': true,
      // },
      // {
      //   'name': 'Hacker News',
      //   'url': 'https://hnrss.org/frontpage',
      //   'cookie': '',
      //   'refreshInterval': 0,
      //   'enableNotification': true,
      // },
      // {
      //   'name': 'NASA Breaking News',
      //   'url': 'https://www.nasa.gov/rss/dyn/breaking_news.rss',
      //   'cookie': '',
      //   'refreshInterval': 0,
      //   'enableNotification': true,
      // },
      // {
      //   'name': 'The Verge',
      //   'url': 'https://www.theverge.com/rss/index.xml',
      //   'cookie': '',
      //   'refreshInterval': 0,
      //   'enableNotification': true,
      // },
    ];
  }
}

