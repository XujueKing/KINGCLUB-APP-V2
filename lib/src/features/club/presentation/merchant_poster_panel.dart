import 'package:flutter/material.dart';

import '../../../core/media/cached_media_image.dart';
import '../data/together_party_draft.dart';
import 'reservation_components.dart' show reservationText;

const _gold = Color(0xffe4c8a0);
const _placeholder = Icon(Icons.image_outlined, color: _gold, size: 28);

Widget _image(TogetherArtwork art) =>
    CachedMediaImage(art.url, fit: BoxFit.contain, placeholder: _placeholder);

void previewMerchantPoster(BuildContext context, TogetherArtwork art) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff292725),
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    reservationText(
                      c,
                      '海报预览|Poster preview|海報預覽|ดูตัวอย่างโปสเตอร์',
                    ),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                    ),
                  ),
                ),
                const CloseButton(color: Colors.white70),
              ],
            ),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(c).height * .58,
                ),
                child: InteractiveViewer(child: _image(art)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<List<TogetherArtwork>?> chooseMerchantPosters(
  BuildContext context,
  List<TogetherArtwork> library,
  List<TogetherArtwork> current,
) {
  final selected = current
      .where((a) => library.any((b) => b.ref == a.ref))
      .toList();
  String t(String s) => reservationText(context, s);
  return showModalBottomSheet<List<TogetherArtwork>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: const Color(0xff292725),
    builder: (c) => StatefulBuilder(
      builder: (c, update) {
        final count = selected.length;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(c).height * .82,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t('选择海报|Select posters|選擇海報|เลือกโปสเตอร์'),
                          style: const TextStyle(
                            fontSize: 17,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const CloseButton(color: Colors.white70),
                    ],
                  ),
                  Text(
                    t(
                      '最多 3 张，按选择顺序展示|Up to 3, in selection order|最多 3 張，按選擇順序展示|เลือกได้สูงสุด 3 รูปตามลำดับ',
                    ),
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  if (library.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        t(
                          '暂无可用海报|No posters available|暫無可用海報|ยังไม่มีโปสเตอร์',
                        ),
                        textAlign: TextAlign.center,
                      ),
                    )
                  else
                    Flexible(
                      child: GridView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              childAspectRatio: .70,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                            ),
                        itemCount: library.length,
                        itemBuilder: (_, i) {
                          final art = library[i],
                              rank = selected.indexWhere(
                                (p) => p.ref == art.ref,
                              );
                          final active = rank >= 0;
                          final enabled = active || count < 3;
                          return Semantics(
                            label: art.name,
                            selected: active,
                            button: true,
                            child: InkWell(
                              key: ValueKey('poster-${art.ref}'),
                              onTap: !enabled
                                  ? null
                                  : () => update(() {
                                      if (active) {
                                        selected.removeAt(rank);
                                      } else {
                                        selected.add(art);
                                      }
                                    }),
                              child: Opacity(
                                opacity: enabled ? 1 : .45,
                                child: Container(
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: const Color(0xff171717),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  foregroundDecoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: active
                                        ? Border.all(color: _gold, width: 2)
                                        : null,
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      _image(art),
                                      Positioned(
                                        right: 6,
                                        top: 6,
                                        child: Container(
                                          width: 22,
                                          height: 22,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: active
                                                ? _gold
                                                : Colors.black54,
                                            border: Border.all(
                                              color: Colors.white60,
                                            ),
                                          ),
                                          child: Text(
                                            active ? '${rank + 1}' : '',
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: const Color(0xff261e16),
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: () => Navigator.pop(c, selected),
                    child: Text(
                      count == 0
                          ? t('沿用活动封面|Use event cover|沿用活動封面|ใช้ภาพปก')
                          : t(
                              '使用所选海报（$count）|Use selected ($count)|使用所選海報（$count）|ใช้โปสเตอร์ ($count)',
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class MerchantPosterPanel extends StatefulWidget {
  const MerchantPosterPanel({
    super.key,
    required this.cover,
    required this.posters,
    required this.onLibrary,
    required this.onUpload,
    required this.onReset,
  });
  final TogetherArtwork? cover;
  final List<TogetherArtwork> posters;
  final VoidCallback? onLibrary, onUpload, onReset;
  @override
  State<MerchantPosterPanel> createState() => _MerchantPosterPanelState();
}

class _MerchantPosterPanelState extends State<MerchantPosterPanel> {
  int index = 0;
  @override
  void didUpdateWidget(MerchantPosterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posters != widget.posters) index = 0;
  }

  @override
  Widget build(BuildContext context) {
    String t(String s) => reservationText(context, s);
    final posters = widget.posters, n = posters.length;
    final art = n > 0 ? posters[index] : widget.cover;
    Widget action(
      IconData icon,
      String label,
      VoidCallback? tap, {
      bool primary = false,
    }) => FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: primary ? _gold : const Color(0xff31302e),
        foregroundColor: primary
            ? const Color(0xff261e16)
            : const Color(0xffeee6dc),
        minimumSize: const Size.fromHeight(40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      onPressed: tap,
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              t('独立海报|Posters|獨立海報|โปสเตอร์'),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t('选填|Optional|選填|ไม่บังคับ'),
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ),
            if (n > 0)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: _gold,
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: widget.onReset,
                child: Text(
                  t('恢复活动封面|Use cover|恢復活動封面|ใช้ภาพปก'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              flex: 40,
              child: InkWell(
                onTap: art == null
                    ? widget.onLibrary
                    : () => previewMerchantPoster(context, art),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: const Color(0xff151515),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: art == null
                      ? const SizedBox(height: 130, child: _placeholder)
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxHeight: 200,
                                minHeight: 88,
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                child: _image(art),
                              ),
                            ),
                            const Positioned(
                              bottom: 7,
                              right: 7,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(7),
                                  ),
                                ),
                                child: Padding(
                                  padding: EdgeInsets.all(5),
                                  child: Icon(
                                    Icons.fullscreen,
                                    size: 17,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              flex: 60,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    n > 0
                        ? t('独立海报 · $n / 3|Posters · $n / 3|獨立海報 · $n / 3|โปสเตอร์ · $n / 3')
                        : art == null
                        ? t(
                            '默认使用活动封面|Defaults to cover|預設使用活動封面|ใช้ภาพปกเป็นค่าเริ่มต้น',
                          )
                        : t('已沿用活动封面|Using event cover|已沿用活動封面|ใช้ภาพปกอยู่'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    n > 0
                        ? t(
                            '更换封面不影响海报|Independent of cover|更換封面不影響海報|ไม่เปลี่ยนตามภาพปก',
                          )
                        : t(
                            '更换封面时自动同步|Updates with cover|更換封面時自動同步|เปลี่ยนตามภาพปก',
                          ),
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  const SizedBox(height: 12),
                  action(
                    Icons.photo_outlined,
                    t('从素材库选择|Choose from library|從素材庫選擇|เลือกจากคลัง'),
                    widget.onLibrary,
                    primary: true,
                  ),
                  const SizedBox(height: 9),
                  action(
                    Icons.file_upload_outlined,
                    t('本地上传|Upload image|本地上傳|อัปโหลดภาพ'),
                    widget.onUpload,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (n > 1)
          Padding(
            padding: const EdgeInsets.only(top: 13),
            child: Wrap(
              spacing: 9,
              children: [
                for (var i = 0; i < n; i++)
                  InkWell(
                    onTap: () => setState(() => index = i),
                    child: Container(
                      width: 49,
                      height: 66,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.black38,
                        borderRadius: BorderRadius.circular(6),
                        border: index == i
                            ? Border.all(color: _gold, width: 2)
                            : null,
                      ),
                      child: _image(posters[i]),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
