import 'dart:convert';

import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

class CampusNotice {
  const CampusNotice({
    required this.title,
    required this.url,
    required this.date,
    required this.department,
    required this.pinned,
  });

  final String title;
  final Uri url;
  final String date;
  final String department;
  final bool pinned;
}

class CampusNoticePage {
  const CampusNoticePage(this.notices, this.page, this.totalPages);

  final List<CampusNotice> notices;
  final int page;
  final int totalPages;
}

class CampusNoticeService {
  static final portal = Uri.parse(
    'https://oa.jlu.edu.cn/defaultroot/PortalInformation!jldxList.action?channelId=179577',
  );

  static Uri pageUrl(int page, {String query = ''}) => portal.replace(
    queryParameters: {
      ...portal.queryParameters,
      'startPage': '$page',
      if (query.trim().isNotEmpty) ...{
        'searchnr': query.trim(),
        'searchlx': '0',
        'searchDate': '',
      },
    },
  );

  Future<CampusNoticePage> fetchPage(int page, {String query = ''}) async {
    final client = http.Client();
    try {
      final response = await client
          .get(pageUrl(page, query: query))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw const FormatException('学校服务器暂时无法访问');
      }
      return parsePage(utf8.decode(response.bodyBytes));
    } finally {
      client.close();
    }
  }

  static CampusNoticePage parsePage(String source) {
    final document = html.parse(source);
    final container = document.querySelector('#itemContainer');
    final pager = document.querySelector('.pagebar');
    if (container != null &&
        container.children.isEmpty &&
        pager == null &&
        document.querySelector('.sub_ul .pages') != null) {
      return const CampusNoticePage([], 1, 1);
    }
    final pagination = RegExp(r'第\s*(\d+)\s*/\s*(\d+)\s*页')
        .firstMatch(pager?.text.replaceAll('\u00a0', ' ') ?? '');
    // A login page or a changed HTML layout must not look like an empty list.
    if (container == null || pagination == null) {
      throw const FormatException('无法识别通知列表，请切换原网页查看');
    }
    final notices = <CampusNotice>[];
    for (final row in container.querySelectorAll('.li')) {
      final link = row.querySelector('a.font14');
      final href = link?.attributes['href'];
      if (link == null || href == null) continue;
      final url = portal.resolve(href);
      if (url.scheme != 'https' ||
          url.host != portal.host ||
          url.path != '/defaultroot/PortalInformation!getInformation.action' ||
          url.queryParameters['id'] == null) {
        continue;
      }
      final title = link.text.trim();
      if (title.isEmpty) continue;
      notices.add(
        CampusNotice(
          title: title.replaceFirst(RegExp(r'^\[置顶\]\s*'), ''),
          url: url,
          date: row.querySelector('.time')?.text.trim() ?? '',
          department: row.querySelector('.column')?.text.trim() ?? '',
          pinned: title.startsWith('[置顶]'),
        ),
      );
    }
    if (container.querySelector('.li') != null && notices.isEmpty) {
      throw const FormatException('通知链接格式已变化，请切换原网页查看');
    }
    final page = int.parse(pagination.group(1)!);
    final totalPages = int.parse(pagination.group(2)!);
    if (page < 1 || totalPages < page) {
      throw const FormatException('通知分页信息异常');
    }
    return CampusNoticePage(List.unmodifiable(notices), page, totalPages);
  }
}
