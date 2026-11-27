import 'package:flutter/services.dart';

class NoticeAttachmentService {
  static const channel = MethodChannel('com.jlu.jlu_cloud/notice_downloads');

  static bool isSchoolDownload(Uri url) =>
      url.scheme == 'https' &&
      url.host == 'oa.jlu.edu.cn' &&
      (url.path == '/defaultroot/rd/download/attachdownload.jsp' ||
          RegExp(
            r'\.(pdf|docx?|xlsx?|pptx?|zip|rar|7z|txt|csv)$',
            caseSensitive: false,
          ).hasMatch(url.path));

  static Future<Map<String, dynamic>> download(
    Uri url,
    String name, {
    String? userAgent,
    String? referer,
  }) async {
    if (!isSchoolDownload(url)) throw const FormatException('无效的学校附件地址');
    return Map<String, dynamic>.from(
      await channel.invokeMapMethod<String, dynamic>('download', {
            'url': url.toString(),
            'name': name,
            'userAgent': userAgent,
            'referer': referer,
          }) ??
          const {},
    );
  }

  static Future<Map<String, dynamic>> status(int id) async =>
      Map<String, dynamic>.from(
        await channel.invokeMapMethod<String, dynamic>('status', {'id': id}) ??
            const {},
      );

  static Future<void> open(int id, String name) =>
      channel.invokeMethod('open', {'id': id, 'name': name});
  static Future<void> share(int id, String name) =>
      channel.invokeMethod('share', {'id': id, 'name': name});
}
