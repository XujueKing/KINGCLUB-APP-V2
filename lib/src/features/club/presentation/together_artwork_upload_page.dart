import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../auth/domain/auth_repository.dart';
import '../data/secure_together_publication.dart';
import '../../../core/design_system/king_components.dart';
import '../../../core/media/cached_media_image.dart';
import '../data/together_party_draft.dart';
import 'reservation_components.dart';

class TogetherArtworkUploadPage extends StatefulWidget {
  const TogetherArtworkUploadPage({
    super.key,
    required this.repository,
    this.storeRef,
  });
  final String? storeRef;
  final SecureTogetherPublication repository;
  @override
  State<TogetherArtworkUploadPage> createState() =>
      _TogetherArtworkUploadPageState();
}

class _TogetherArtworkUploadPageState extends State<TogetherArtworkUploadPage> {
  final _name = TextEditingController(text: '我的组局海报');
  Uint8List? _bytes;
  String? _request, _submittedName, _error;
  bool _busy = false;
  List<Map<String, String>> _items = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String t(String s) => reservationText(context, s);
  bool _loading = true;
  static const gold = Color(0xffecd3af);
  static const muted = Color(0xffbcb5ae);
  static const tile = Color(0xff212121);

  Future<void> _load() async {
    try {
      final items = await widget.repository.myArtwork(
        storeRef: widget.storeRef,
      );
      if (mounted) {
        setState(() {
          _items = items;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is AuthFailure
              ? e.message
              : t('读取素材失败，请下拉刷新|Pull down to retry|請下拉重新整理|ดึงลงเพื่อโหลดใหม่'),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<T?> _sheet<T>(String title, Widget child) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff292725),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(c),
                    icon: const Icon(Icons.close, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              child,
            ],
          ),
        ),
      ),
    ),
  );

  Widget _button(String label, VoidCallback? action, {Color color = gold}) =>
      FilledButton(
        onPressed: action,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: color == gold ? Colors.black : Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
      );

  Widget _image(Map<String, String> item, {bool small = false}) =>
      CachedMediaImage(
        item['url']!,
        private: item['status'] != 'approved',
        contentKey: 'art-${item['ref']}',
        fit: BoxFit.contain,
        cacheWidth: small ? 540 : null,
        errorBuilder: (_, _, _) => const Center(
          child: Icon(Icons.broken_image_outlined, color: muted),
        ),
      );

  String _status(Map<String, String> item) => switch (item['status']) {
    'approved' => t('已可用|Available|已可用|พร้อมใช้'),
    'pending' => t('审核中|Pending|審核中|รอตรวจสอบ'),
    _ => t('未通过|Rejected|未通過|ไม่ผ่าน'),
  };

  Future<void> _view(Map<String, String> item) async {
    final use = await _sheet<bool>(
      item['name']!,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * .53,
            child: InteractiveViewer(child: _image(item)),
          ),
          const SizedBox(height: 16),
          if (item['status'] == 'approved')
            _button(
              t('用作活动海报|Use poster|用作活動海報|ใช้โปสเตอร์'),
              () => Navigator.pop(context, true),
            )
          else
            Text(
              [
                _status(item),
                if (item['reason']!.isNotEmpty) item['reason'],
              ].join(' · '),
              style: const TextStyle(color: muted),
            ),
        ],
      ),
    );
    if (use == true && mounted) {
      Navigator.pop(
        context,
        TogetherArtwork(
          ref: item['ref']!,
          name: item['name']!,
          url: item['url']!,
          status: TogetherArtworkStatus.approved,
        ),
      );
    }
  }

  Future<void> _remove(Map<String, String> item) async {
    final yes = await _sheet<bool>(
      t('删除这张海报？|Delete this poster?|刪除這張海報？|ลบโปสเตอร์นี้ไหม'),
      Column(
        children: [
          Row(
            children: [
              SizedBox(width: 62, height: 88, child: _image(item, small: true)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item['name']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      t(
                        '将从素材库移除，不影响已发布的活动。|Published events will keep this poster.|將從素材庫移除，不影響已發布的活動。|ไม่กระทบกิจกรรมที่เผยแพร่แล้ว',
                      ),
                      style: const TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _button(
                  t('取消|Cancel|取消|ยกเลิก'),
                  () => Navigator.pop(context),
                  color: const Color(0xff403e3b),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _button(
                  t('确认删除|Delete|確認刪除|ลบ'),
                  () => Navigator.pop(context, true),
                  color: const Color(0xffce514c),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.repository.removeArtwork(
        item['ref']!,
        storeRef: widget.storeRef,
      );
      if (mounted) {
        setState(() => _items.removeWhere((a) => a['ref'] == item['ref']));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AuthFailure
                  ? e.message
                  : t('删除失败，请重试|Delete failed|刪除失敗|ลบไม่สำเร็จ'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      Uint8List? bytes;
      for (final edge in [1600, 1200, 960, 720]) {
        bytes = await FlutterImageCompress.compressWithFile(
          file.path,
          minWidth: edge,
          minHeight: edge,
          quality: 85,
          keepExif: false,
        );
        if (bytes != null && bytes.length <= 800000) break;
      }
      if (bytes == null || bytes.isEmpty || bytes.length > 800000) {
        throw const AuthFailure('IMAGE_SIZE', '图片无法压缩，请选择其他图片');
      }
      if (mounted) setState(() => _bytes = bytes);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is AuthFailure ? e.message : '无法读取图片，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted && _bytes != null) await _confirmUpload();
  }

  Future<void> _upload() async {
    if (_bytes == null || _busy) return;
    if (_name.text.trim().isEmpty || _name.text.trim().length > 128) {
      setState(() => _error = '请填写128字以内的素材名称');
      return;
    }
    _request ??= const Uuid().v4();
    _submittedName ??= _name.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.submitArtwork(
        storeRef: widget.storeRef,
        requestRef: _request!,
        name: _submittedName!,
        bytes: _bytes!,
      );
      if (!mounted) return;
      setState(() {
        _bytes = null;
        _request = null;
        _submittedName = null;
      });
      await _load();
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is AuthFailure ? e.message : '结果尚未确认，请重试原上传');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmUpload() async {
    _name.text = _submittedName ?? t('我的组局海报|My poster|我的組局海報|โปสเตอร์ของฉัน');
    final yes = await _sheet<bool>(
      t('上传海报|Upload poster|上傳海報|อัปโหลดโปสเตอร์'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.memory(
            _bytes!,
            height: MediaQuery.sizeOf(context).height * .38,
            fit: BoxFit.contain,
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _name,
            enabled: _request == null,
            maxLength: 128,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              labelText: t('素材名称|Name|素材名稱|ชื่อ'),
              filled: true,
              fillColor: const Color(0xff1a1918),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _name,
            builder: (c, v, _) => _button(
              widget.storeRef != null
                  ? t('直接上传|Upload|直接上傳|อัปโหลด')
                  : t('提交审核|Submit for review|提交審核|ส่งตรวจสอบ'),
              v.text.trim().isEmpty ? null : () => Navigator.pop(c, true),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (yes == true) {
      await _upload();
    } else {
      setState(() {
        _request = null;
        _bytes = null;
        _submittedName = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = _items.length;
    return Scaffold(
      backgroundColor: const Color(0xff111111),
      appBar: kingAppBar(
        context: context,
        title: Text(t('上传活动素材|Event artwork|上傳活動素材|อัปโหลดรูปกิจกรรม')),
        backgroundColor: const Color(0xff111111),
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () async {
            if (!_busy) await _load();
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Material(
                color: const Color(0xff28241f),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: _busy || _loading
                      ? null
                      : (_request == null ? _pick : _confirmUpload),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 18,
                    ),
                    child: Row(
                      children: [
                        Container(
                          height: 46,
                          width: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xff493d2f),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.file_upload_outlined,
                            color: gold,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _request == null
                                    ? t(
                                        '上传海报|Upload poster|上傳海報|อัปโหลดโปสเตอร์',
                                      )
                                    : t('重试原上传|Retry upload|重試上傳|ลองใหม่'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: gold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.storeRef != null
                                    ? t(
                                        '从相册选择，上传后可直接使用|Choose a photo to use immediately|從相簿選擇，上傳後可直接使用|เลือกจากอัลบั้มแล้วใช้ได้ทันที',
                                      )
                                    : t(
                                        '从相册选择，审核通过后可使用|Choose a photo for review|從相簿選擇，審核通過後可使用|เลือกภาพเพื่อส่งตรวจสอบ',
                                      ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xffbfb3a4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: gold, size: 21),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  Text(
                    t('我的素材|My artwork|我的素材|รูปของฉัน'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 9),
                  if (!_loading)
                    Text(
                      t('$count 张|$count posters|$count 張|$count รูป'),
                      style: const TextStyle(fontSize: 13, color: muted),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.pinkAccent)),
              if (_loading || _busy) const LinearProgressIndicator(color: gold),
              if (!_loading && count == 0 && _error == null)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Column(
                    children: [
                      const Icon(Icons.photo_outlined, color: muted, size: 38),
                      const SizedBox(height: 12),
                      Text(
                        t('还没有上传海报|No posters yet|還沒有上傳海報|ยังไม่มีโปสเตอร์'),
                        style: const TextStyle(color: muted),
                      ),
                    ],
                  ),
                ),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 13,
                  runSpacing: 16,
                  children: [
                    for (final item in _items)
                      SizedBox(
                        width: (box.maxWidth - 13) / 2,
                        child: Material(
                          color: tile,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              InkWell(
                                onTap: _busy ? null : () => _view(item),
                                child: AspectRatio(
                                  aspectRatio: 600 / 873,
                                  child: ColoredBox(
                                    color: const Color(0xff171717),
                                    child: _image(item, small: true),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 8, 0, 9),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item['name']!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _status(item),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: t('删除|Delete|刪除|ลบ'),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: muted,
                                        size: 21,
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _remove(item),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
