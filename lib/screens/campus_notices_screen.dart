import 'dart:async';

import 'package:flutter/material.dart';

import '../services/campus_notice_service.dart';
import 'campus_notice_browser.dart';

class CampusNoticesScreen extends StatefulWidget {
  const CampusNoticesScreen({super.key, this.service});

  final CampusNoticeService? service;

  @override
  State<CampusNoticesScreen> createState() => _CampusNoticesScreenState();
}

class _CampusNoticesScreenState extends State<CampusNoticesScreen> {
  late final _service = widget.service ?? CampusNoticeService();
  final _scroll = ScrollController();
  final _search = TextEditingController();
  String _query = '';
  CampusNoticePage? _data;
  bool _loading = false;
  bool _original = false;
  Uri? _originalUrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(1);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load(int page, {String? query}) async {
    if (_loading) return;
    final requestedQuery = (query ?? _query).trim();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _service.fetchPage(page, query: requestedQuery);
      if (!mounted) return;
      final changedQuery = requestedQuery != _query;
      final changedPage = changedQuery || _data?.page != data.page;
      setState(() {
        _data = data;
        _query = requestedQuery;
        if (changedQuery) _originalUrl = null;
      });
      if (changedPage && _scroll.hasClients) _scroll.jumpTo(0);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = switch (error) {
          FormatException(:final message) => message,
          TimeoutException() => '获取通知超时，请检查网络后重试',
          _ => '获取通知失败，请检查网络，或切换原网页查看',
        };
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openNotice(CampusNotice notice) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            toolbarHeight: 48,
            title: const Text(
              '通知正文',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
            ),
          ),
          body: CampusNoticeBrowser(url: notice.url, focusContent: true),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 48,
        titleSpacing: 0,
        title: const Text(
          '校内通知',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 10),
                ),
                minimumSize: const WidgetStatePropertyAll(Size(56, 32)),
                textStyle: const WidgetStatePropertyAll(
                  TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
                ),
                side: WidgetStatePropertyAll(
                  BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
              ),
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('本站')),
                ButtonSegment(value: true, label: Text('原网页')),
              ],
              selected: {_original},
              onSelectionChanged: (selection) => setState(() {
                _original = selection.single;
                if (_original) {
                  _originalUrl ??= CampusNoticeService.pageUrl(
                    _data?.page ?? 1,
                    query: _query,
                  );
                }
              }),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (!_original)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: TextField(
                  controller: _search,
                  style: const TextStyle(fontSize: 13),
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _loading ? null : (_) => _submitSearch(),
                  decoration: InputDecoration(
                    hintText: '搜索通知标题 · 全部通知',
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerLow,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(Icons.search, size: 18),
                    prefixIconConstraints: const BoxConstraints(minWidth: 36),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_search.text.isNotEmpty)
                          IconButton(
                            tooltip: '清空搜索',
                            iconSize: 16,
                            onPressed: _loading
                                ? null
                                : () {
                                    _search.clear();
                                    FocusScope.of(context).unfocus();
                                    _load(1, query: '');
                                  },
                            icon: const Icon(Icons.close),
                          ),
                        TextButton(
                          onPressed: _loading ? null : _submitSearch,
                          style: TextButton.styleFrom(
                            textStyle: const TextStyle(fontSize: 12),
                            minimumSize: const Size(44, 36),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: const Text('搜索'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Offstage(offstage: _original, child: _nativeList(context)),
                  if (_originalUrl != null)
                    Offstage(
                      offstage: !_original,
                      child: CampusNoticeBrowser(
                        url: _originalUrl!,
                        active: _original,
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

  void _submitSearch() {
    FocusScope.of(context).unfocus();
    _load(1, query: _search.text);
  }

  Widget _nativeList(BuildContext context) {
    final data = _data;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
                TextButton(
                  onPressed: _loading ? null : () => _load(data?.page ?? 1),
                  child: const Text('重试'),
                ),
              ],
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(data?.page ?? 1),
            child: ListView.separated(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              itemCount: data == null || data.notices.isEmpty
                  ? 1
                  : data.notices.length,
              separatorBuilder: (_, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (data == null || data.notices.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 64),
                    child: Center(
                      child: Text(
                        _loading
                            ? '正在获取校内通知…'
                            : _error != null
                            ? '下拉刷新或切换原网页查看'
                            : _query.isNotEmpty
                            ? '未找到相关通知'
                            : '暂无通知',
                      ),
                    ),
                  );
                }
                final notice = data.notices[index];
                return Card(
                  margin: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openNotice(notice),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (notice.pinned) ...[
                            Text(
                              '置顶',
                              style: TextStyle(
                                color: scheme.primary,
                                fontWeight: FontWeight.w500,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(height: 3),
                          ],
                          Text(
                            notice.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            [
                              notice.date,
                              notice.department,
                            ].where((text) => text.isNotEmpty).join(' · '),
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (data != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _loading || data.page <= 1
                      ? null
                      : () => _load(data.page - 1),
                  child: const Text('上一页'),
                ),
                Flexible(
                  child: Text(
                    '第 ${data.page} / ${data.totalPages} 页',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                OutlinedButton(
                  onPressed: _loading || data.page >= data.totalPages
                      ? null
                      : () => _load(data.page + 1),
                  child: const Text('下一页'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
