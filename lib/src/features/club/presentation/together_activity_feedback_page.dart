import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_notice.dart';

const _background = Color(0xFF1B1918);
const _section = Color(0xFF2A2724);
const _ink = Color(0xFFF4EEE6);
const _muted = Color(0xFFC5BCB0);
const _accent = Color(0xFFE2C5A4);
const _fieldStyle = TextStyle(
  color: _ink,
  fontSize: 14,
  height: 1.5,
  letterSpacing: 0,
);
const _hint = TextStyle(
  color: Color(0xFFA89E94),
  fontSize: 14,
  height: 1.5,
  letterSpacing: 0,
);

class TogetherActivityFeedbackPage extends StatefulWidget {
  const TogetherActivityFeedbackPage({super.key});

  @override
  State<TogetherActivityFeedbackPage> createState() =>
      _TogetherActivityFeedbackPageState();
}

class _TogetherActivityFeedbackPageState
    extends State<TogetherActivityFeedbackPage> {
  final _photos = <XFile>[];
  String _description = '';
  bool _picking = false;
  static const _minimum = 5;
  static const _maximum = 300;

  Future<void> _pickPhotos() async {
    FocusScope.of(context).unfocus();
    setState(() => _picking = true);
    try {
      final photos = await ImagePicker().pickMultiImage();
      if (!mounted || photos.isEmpty) return;
      setState(() {
        _photos.addAll(photos);

      });
    } on PlatformException {
      if (mounted) KingNotice.of(context).show('暂时无法选择图片，请重试');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSubmit = _description.trim().characters.length >= _minimum;
    return Scaffold(
      backgroundColor: _background,
      appBar: kingAppBar(context: context, title: const Text('意见反馈')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                children: [
                  _FeedbackSection(
                    children: [
                      const Text('反馈描述', style: _labelStyle),
                      const SizedBox(height: 20),
                      Semantics(
                        label: '反馈描述',
                        child: TextField(
                          style: _fieldStyle,
                          cursorColor: _accent,
                          keyboardType: TextInputType.multiline,
                          textInputAction: TextInputAction.newline,
                          minLines: 5,
                          maxLines: 5,
                          maxLength: _maximum,
                          maxLengthEnforcement: MaxLengthEnforcement.enforced,
                          decoration: _inputDecoration.copyWith(
                            hintText: '说说您的建议或问题（至少 5 字）',
                            counterText: '',
                          ),
                          onChanged: (text) => setState(() {
                            _description = text;

                          }),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        children: [
                          for (final (index, photo) in _photos.indexed)
                            _FeedbackPhoto(
                              photo: photo,
                              index: index,
                              onRemove: () => setState(() {
                                _photos.removeAt(index);

                              }),
                            ),
                          _AddFeedbackPhoto(
                            onTap: _picking ? null : _pickPhotos,
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_description.characters.length}/$_maximum',
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 12,
                            height: 1.4,
                            letterSpacing: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _FeedbackSection(
                    children: [
                      const Text.rich(
                        TextSpan(
                          text: '联系方式',
                          children: [
                            TextSpan(
                              text: '  （选填）',
                              style: TextStyle(
                                color: _muted,
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                        style: _labelStyle,
                      ),
                      const SizedBox(height: 14),
                      Semantics(
                        label: '联系方式（选填）',
                        child: TextField(
                          style: _fieldStyle,
                          cursorColor: _accent,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          decoration: _inputDecoration.copyWith(
                            hintText: '请输入您的手机号',
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 8,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 1, color: Color(0xFF403831)),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 10, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(
                    onPressed: canSubmit
                        ? () {
                            FocusScope.of(context).unfocus();
                            KingNotice.of(context).show('反馈服务暂不可用');
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      backgroundColor: _accent,
                      foregroundColor: const Color(0xFF201813),
                      disabledBackgroundColor: const Color(0xFF39322B),
                      disabledForegroundColor: const Color(0xFFA79B8C),
                      side: BorderSide(
                        color: canSubmit ? _accent : const Color(0xFF514439),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0,
                      ),
                    ),
                    child: const Text('提交反馈'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _labelStyle = TextStyle(
  color: _ink,
  fontSize: 15,
  fontWeight: FontWeight.w600,
  letterSpacing: 0,
);

const _inputDecoration = InputDecoration(
  filled: false,
  hintStyle: _hint,
  isDense: true,
  contentPadding: EdgeInsets.zero,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
);

class _FeedbackSection extends StatelessWidget {
  const _FeedbackSection({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: _section,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _AddFeedbackPhoto extends StatelessWidget {
  const _AddFeedbackPhoto({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 80,
    child: Material(
      color: const Color(0xFF35302B),
      borderRadius: BorderRadius.circular(10),
      child: CustomPaint(
        foregroundPainter: const _PhotoButtonBorder(),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                'assets/legacy/onboarding/camera.png',
                width: 25,
                height: 23,
                fit: BoxFit.contain,
                color: _accent,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 7),
              const Text(
                '添加图片',
                style: TextStyle(
                  color: _accent,
                  fontSize: 12,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PhotoButtonBorder extends CustomPainter {
  const _PhotoButtonBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(.5),
          const Radius.circular(10),
        ),
      );
    final paint = Paint()
      ..color = const Color(0xFF776859)
      ..style = PaintingStyle.stroke;
    final perimeter = path.computeMetrics().first;
    for (double start = 0; start < perimeter.length; start += 4) {
      canvas.drawPath(perimeter.extractPath(start, start + 2), paint);
    }
  }

  @override
  bool shouldRepaint(_PhotoButtonBorder oldDelegate) => false;
}

class _FeedbackPhoto extends StatelessWidget {
  const _FeedbackPhoto({
    required this.photo,
    required this.index,
    required this.onRemove,
  });

  final XFile photo;
  final int index;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 80,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.file(
            File(photo.path),
            fit: BoxFit.cover,
            cacheWidth: 240,
            semanticLabel: '反馈图片 ${index + 1}',
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFF393430),
              child: Icon(Icons.broken_image_outlined, color: _muted),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: '移除图片 ${index + 1}',
            onPressed: onRemove,
            style: IconButton.styleFrom(
              backgroundColor: const Color(0xD91B1918),
              foregroundColor: _ink,
              minimumSize: const Size.square(32),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.close_rounded, size: 16),
          ),
        ),
      ],
    ),
  );
}
