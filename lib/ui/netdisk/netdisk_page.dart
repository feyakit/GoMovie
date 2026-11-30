import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core_bridge.dart';
import '../../local_store.dart';
import '../app_scope.dart';
import '../detail/detail_page.dart';
import '../player/playback_handle.dart';
import '../player/playback_page.dart';
import '../shell/app_shell.dart';
import '../widgets/group_card.dart';

bool isNetdiskAuthError(String error, {String source = ''}) {
  final lower = error.toLowerCase();
  final mentionsAuth =
      error.contains('未登录') ||
      error.contains('登录态') ||
      error.contains('重新登录') ||
      error.contains('登录已失效') ||
      error.contains('已过期') ||
      lower.contains('cookie');
  if (!mentionsAuth) return false;
  return source == 'quark' ||
      source == 'uc' ||
      error.contains('网盘') ||
      error.contains('夸克') ||
      lower.contains('quark') ||
      lower.contains('uc');
}

/// 网盘频道：扫码登录夸克 → 粘贴分享链接 → 选集播放。
///
/// 说明：分享列表免登录即可解析；播放需要登录态（cookie 只存本机）。
class NetdiskPage extends StatefulWidget {
  const NetdiskPage({super.key, this.store});
  final LocalStore? store;

  @override
  State<NetdiskPage> createState() => _NetdiskPageState();
}

class _NetdiskPageState extends State<NetdiskPage> {
  final _link = TextEditingController();
  final _tvboxUrl = TextEditingController();
  bool _loading = false;
  bool _loggedIn = false;
  bool _ucLoggedIn = false;
  String _status = '';
  String _ucStatus = '';
  String _tvboxSummary = '未订阅饭太硬 / TVBox 接口';
  int _tvboxSupported = 0;
  List<Map<String, dynamic>> _episodes = const [];
  String _shareUrl = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshStatus());
    });
  }

  @override
  void dispose() {
    _link.dispose();
    _tvboxUrl.dispose();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    try {
      final repo = AppScope.of(context).repository;
      final data = await repo.netdiskStatus();
      final ready = data['ready'] as Map? ?? const {};
      final tvbox = await repo.tvboxStatus();
      if (!mounted) return;
      final subUrl = tvbox['url'] as String? ?? '';
      final supported = tvbox['supportedCount'] as int? ?? 0;
      final skipped = tvbox['skippedCount'] as int? ?? 0;
      if (subUrl.isNotEmpty && _tvboxUrl.text.isEmpty) {
        _tvboxUrl.text = subUrl;
      }
      setState(() {
        _loggedIn = ready['quark'] == true;
        _ucLoggedIn = ready['uc'] == true;
        _status = _loggedIn ? '夸克已登录' : '夸克未登录';
        _ucStatus = _ucLoggedIn ? 'UC 网盘已登录' : 'UC 网盘未登录';
        _tvboxSupported = supported;
        _tvboxSummary = subUrl.isEmpty
            ? '未订阅饭太硬 / TVBox 接口'
            : '已加载 $supported 个站源${skipped > 0 ? '，跳过 $skipped 个不支持的' : ''}';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _status = '$error');
    }
  }

  Future<void> _login() async {
    setState(() => _loading = true);
    try {
      final repo = AppScope.of(context).repository;
      final state = await repo.netdiskLogin();
      final id = state['id'] as String? ?? '';
      final png = state['qrBase64'] as String? ?? '';
      if (id.isEmpty || png.isEmpty) {
        throw StateError('无法获取登录二维码');
      }
      if (!mounted) return;
      setState(() => _loading = false);
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _QrDialog(session: id, png: png, repo: repo),
      );
      if (ok == true) {
        await _refreshStatus();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _logout(String provider) async {
    try {
      await AppScope.of(context).repository.netdiskLogout(provider);
      if (!mounted) return;
      await _refreshStatus();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _loginCookie(String provider, String title) async {
    var input = '';
    final cookie = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('$title Cookie 登录'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SizedBox(
            width: double.maxFinite,
            child: TextField(
              minLines: 3,
              maxLines: 6,
              autofocus: true,
              onChanged: (value) => input = value,
              decoration: const InputDecoration(
                hintText: '粘贴网页端完整 Cookie（需包含 __puus）',
                border: OutlineInputBorder(),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, input.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (cookie == null || cookie.isEmpty || !mounted) return;
    setState(() => _loading = true);
    try {
      await AppScope.of(context).repository.netdiskSetCookie(provider, cookie);
      await _refreshStatus();
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$title 登录已保存')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _cleanupTemp(String provider) async {
    setState(() => _loading = true);
    try {
      final res = await AppScope.of(
        context,
      ).repository.netdiskCleanup(provider: provider);
      final deleted = res['deleted'] as int? ?? 0;
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('已清理 $deleted 个临时转存文件')));
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _subscribeTVBox() async {
    final url = _tvboxUrl.text.trim();
    if (url.isEmpty) {
      setState(() => _tvboxSummary = '请先填写订阅地址（http/https 开头）');
      return;
    }
    setState(() {
      _loading = true;
      _tvboxSummary = '正在同步订阅…';
    });
    try {
      await AppScope.of(context).repository.tvboxSubscribe(url);
      await _refreshStatus();
      if (!mounted) return;
      // 结果留在页面上，不要只弹一次 SnackBar：国内直连失败时那句提示 4 秒就没了，用户没法排查。
      setState(() {
        _loading = false;
        _tvboxSummary = _tvboxSupported > 0
            ? '订阅成功：已注册 $_tvboxSupported 个站源，回到「发现」切换站源即可使用'
            : '订阅成功，但里面没有当前可用的站源（纯 .js / 解析型站点暂不支持）';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _tvboxSummary = '订阅失败：$error';
      });
    }
  }

  Future<void> _clearTVBox() async {
    setState(() => _loading = true);
    try {
      await AppScope.of(context).repository.tvboxClear();
      _tvboxUrl.clear();
      await _refreshStatus();
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _parse() async {
    final url = _link.text.trim();
    if (url.isEmpty) return;
    setState(() {
      _loading = true;
      _episodes = const [];
      _shareUrl = url;
    });
    try {
      final data = await AppScope.of(context).repository.netdiskShare(url);
      final rows = (data['episodes'] as List? ?? const [])
          .map((row) => Map<String, dynamic>.from(row as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _episodes = rows;
        _loading = false;
        _status = rows.isEmpty ? '这个分享里没有可播放的视频' : '共 ${rows.length} 集';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _status = '$error';
      });
    }
  }

  Future<void> _openDetail() async {
    final store = widget.store;
    final url = _link.text.trim();
    if (store == null || url.isEmpty) return;
    setState(() => _loading = true);
    try {
      final drama = await AppScope.of(context).repository.netdiskOpenShare(url);
      if (!mounted) return;
      setState(() => _loading = false);
      openPage<void>(context, (_) => DetailPage(store: store, drama: drama));
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  Future<void> _play(int index) async {
    final store = widget.store;
    if (store == null || _shareUrl.isEmpty) return;
    setState(() => _loading = true);
    try {
      final scope = AppScope.of(context);
      final repo = scope.repository;
      final drama = await repo.netdiskOpenShare(_shareUrl);
      final detail = await repo.detail(drama);
      if (!mounted) return;
      setState(() => _loading = false);
      final safeIndex = index.clamp(
        0,
        detail.episodes.isEmpty ? 0 : detail.episodes.length - 1,
      );
      await openPage<void>(
        context,
        (_) => PlaybackPage(
          store: store,
          handle: PlaybackHandle(
            repository: repo,
            store: store,
            detail: detail,
            index: safeIndex,
            preopen: store.playbackPreferences.preopens(
              television: scope.television,
            ),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('网盘与订阅')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: LinearProgressIndicator(minHeight: 3),
                  ),
                const SectionHeader(title: '网盘账号'),
                GroupCard(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _loggedIn
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_outlined,
                          size: 20,
                          color: _loggedIn
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      title: const Text(
                        '夸克网盘',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(_status.isEmpty ? '正在检查登录态…' : _status),
                      trailing: _loggedIn
                          ? TextButton(
                              onPressed: () => _logout('quark'),
                              child: const Text('退出登录'),
                            )
                          : FilledButton(
                              onPressed: _loading ? null : _login,
                              child: const Text('扫码登录'),
                            ),
                    ),
                    if (_loggedIn)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _loading
                                ? null
                                : () => _cleanupTemp('quark'),
                            icon: const Icon(
                              Icons.cleaning_services_outlined,
                              size: 16,
                            ),
                            label: const Text('清理临时目录 (gomovie_tmp)'),
                          ),
                        ),
                      ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _ucLoggedIn
                              ? Icons.cloud_done_rounded
                              : Icons.cloud_outlined,
                          size: 20,
                          color: _ucLoggedIn
                              ? colors.primary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                      title: const Text(
                        'UC 网盘',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _ucStatus.isEmpty ? '正在检查登录态…' : _ucStatus,
                      ),
                      trailing: _ucLoggedIn
                          ? TextButton(
                              onPressed: () => _logout('uc'),
                              child: const Text('退出登录'),
                            )
                          : OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _loginCookie('uc', 'UC 网盘'),
                              child: const Text('Cookie 登录'),
                            ),
                    ),
                    if (_ucLoggedIn)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 12, 10),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _loading
                                ? null
                                : () => _cleanupTemp('uc'),
                            icon: const Icon(
                              Icons.cleaning_services_outlined,
                              size: 16,
                            ),
                            label: const Text('清理临时目录 (gomovie_tmp)'),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: '饭太硬 / TVBox 接口订阅'),
                GroupCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _tvboxSummary,
                            style: text.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _tvboxUrl,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    hintText: '输入订阅 JSON 地址 (http/https)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _loading ? null : _subscribeTVBox,
                                child: const Text('同步'),
                              ),
                            ],
                          ),
                          if (_tvboxUrl.text.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: _loading ? null : _clearTVBox,
                                child: const Text('清除订阅'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const SectionHeader(title: '网盘分享链接直解'),
                GroupCard(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _link,
                            decoration: const InputDecoration(
                              labelText: '粘贴夸克 / UC 网盘分享链接',
                              hintText:
                                  'https://pan.quark.cn/s/xxxx 或 https://drive.uc.cn/s/xxxx',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            maxLines: 1,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              if (widget.store != null)
                                FilledButton.icon(
                                  onPressed: _loading ? null : _openDetail,
                                  icon: const Icon(
                                    Icons.play_circle_outline_rounded,
                                  ),
                                  label: const Text('打开剧集详情页播放'),
                                ),
                              FilledButton.tonalIcon(
                                onPressed: _loading ? null : _parse,
                                icon: const Icon(Icons.search_rounded),
                                label: Text(_loading ? '处理中…' : '解析文件列表'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_episodes.isNotEmpty) const Divider(height: 1),
                    for (var i = 0; i < _episodes.length; i++) ...[
                      if (i > 0) const Divider(height: 1, indent: 52),
                      NetdiskFileRow(
                        index: i,
                        name: '${_episodes[i]['name'] ?? ''}',
                        sizeLabel: _sizeText(_episodes[i]['size']),
                        onTap: () => _play(i),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _sizeText(Object? raw) => netdiskSizeLabel(raw);
}

class NetdiskFileRow extends StatelessWidget {
  const NetdiskFileRow({
    super.key,
    required this.index,
    required this.name,
    required this.sizeLabel,
    required this.onTap,
  });

  final int index;
  final String name;
  final String sizeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            SizedBox(
              width: 28,
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    name,
                    softWrap: true,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (sizeLabel.isNotEmpty)
                    Text(
                      sizeLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            Icon(Icons.play_arrow_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

String netdiskSizeLabel(Object? raw) {
  final size = (raw as num?)?.toDouble() ?? 0;
  if (size <= 0) return '';
  if (size > 1024 * 1024 * 1024) {
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }
  return '${(size / (1024 * 1024)).toStringAsFixed(0)} MB';
}

/// 显示二维码并轮询登录结果。
class _QrDialog extends StatefulWidget {
  const _QrDialog({
    required this.session,
    required this.png,
    required this.repo,
  });
  final String session;
  final String png;
  final AppRepository repo;

  @override
  State<_QrDialog> createState() => _QrDialogState();
}

class _QrDialogState extends State<_QrDialog> {
  Timer? _timer;
  late final Uint8List _bytes;
  var _polling = false;
  var _closed = false;
  String _hint = '用夸克 App 扫码并确认登录';

  @override
  void initState() {
    super.initState();
    _bytes = Uint8List.fromList(base64Decode(widget.png));
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling || _closed) return;
    _polling = true;
    try {
      final state = await widget.repo.netdiskLoginPoll(widget.session);
      final status = state['status'] as String? ?? '';
      if (!mounted || _closed) return;
      if (status == 'done') {
        _closed = true;
        _timer?.cancel();
        Navigator.of(context).pop(true);
        return;
      }
      if (status == 'expired' || status == 'error') {
        _timer?.cancel();
        setState(() => _hint = state['message'] as String? ?? '登录失败，请重试');
        return;
      }
      if (status == 'scanned') {
        setState(() => _hint = '已扫码，正在保存登录态…');
      }
    } catch (_) {
      // 轮询失败不打断，下一轮继续。
    } finally {
      _polling = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final qrSize = (screen.shortestSide * 0.56).clamp(160.0, 240.0);
    return AlertDialog(
      scrollable: true,
      title: const Text('扫码登录夸克网盘'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: qrSize,
            height: qrSize,
            child: Image.memory(_bytes, fit: BoxFit.contain),
          ),
          const SizedBox(height: 12),
          Text(_hint, textAlign: TextAlign.center),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            _closed = true;
            _timer?.cancel();
            Navigator.of(context).pop(false);
          },
          child: const Text('取消'),
        ),
      ],
    );
  }
}
