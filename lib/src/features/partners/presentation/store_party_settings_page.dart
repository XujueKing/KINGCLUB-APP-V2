import 'package:flutter/material.dart';

import '../../../core/design_system/king_switch.dart';
import '../../auth/domain/auth_repository.dart';
import '../../club/presentation/reservation_components.dart';
import '../../commerce/presentation/product_listing_page.dart';
import '../data/store_party_settings.dart';

String storePartySettingsTitle(BuildContext context) => reservationText(
  context,
  '个人组局设置|Member-hosted events|個人組局設定|ตั้งค่ากิจกรรมที่สมาชิกจัด',
);

class StorePartySettingsPage extends StatefulWidget {
  const StorePartySettingsPage({
    super.key,
    required this.storeRef,
    required this.storeName,
    this.call,
  });

  final String storeRef, storeName;
  final StorePartySettingsCall? call;

  @override
  State<StorePartySettingsPage> createState() => _StorePartySettingsPageState();
}

class _StorePartySettingsPageState extends State<StorePartySettingsPage> {
  late final _repository = StorePartySettingsRepository(
    storeRef: widget.storeRef,
    call: widget.call,
  );
  StorePartySettings? _current;
  Object? _failure;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool? enabled}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      _current = enabled == null
          ? await _repository.read()
          : await _repository.save(enabled, _current!.revision);
    } catch (error) {
      _current = null;
      _failure = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _text(String values) => reservationText(context, values);

  @override
  Widget build(BuildContext context) => reservationScaffold(
    context,
    title: storePartySettingsTitle(context),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        reservationPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              reservationSummaryHeader(
                store: widget.storeName,
                subtitle: _text(
                  '开启前，请先配置并上架本店「一起玩」套餐。|Set up and list a Together package for this store before enabling.|開啟前，請先設定並上架本店「一起玩」套餐。|ตั้งค่าและเปิดขายแพ็กเกจเล่นด้วยกันของร้านก่อนเปิดใช้',
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.storefront_outlined),
                label: Text(
                  _text(
                    '活动发布身份与套餐|Publisher and packages|活動發布身分與套餐|ผู้เผยแพร่และแพ็กเกจ',
                  ),
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProductListingPage(storeRef: widget.storeRef),
                          ),
                        );
                        if (mounted) await _load();
                      },
              ),
              if (_failure != null)
                _error(_failure)
              else if (_current == null)
                Text(
                  _text(
                    '正在读取设置…|Loading settings…|正在讀取設定…|กำลังโหลดการตั้งค่า…',
                  ),
                )
              else
                KingSwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    _text(
                      '允许会员在本店发起组局|Allow members to host events here|允許會員在本店發起組局|อนุญาตให้สมาชิกจัดกิจกรรมที่ร้านนี้',
                    ),
                  ),
                  subtitle: Text(
                    _text(
                      _busy ? '正在保存…|Saving…|正在儲存…|กำลังบันทึก…' : '仅影响新发布的个人活动|Only affects new member-hosted events|僅影響新發布的個人活動|มีผลเฉพาะกิจกรรมใหม่ที่สมาชิกจัด',
                    ),
                  ),
                  value: _current!.enabled,
                  onChanged: _busy ? null : (value) => _load(enabled: value),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _error(Object? error) {
    final code = error is AuthFailure ? error.code : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text(switch (code) {
            'TOGETHER_OFFICIAL_FORBIDDEN' => '请由店主启用本店官方账号后设置。|The store owner must activate the official store account first.|請由店主啟用本店官方帳號後設定。|เจ้าของร้านต้องเปิดใช้งานบัญชีทางการของร้านก่อน',
            'STORE_PARTY_SETTINGS_CHANGED' => '设置已被修改，请重新读取后再操作。|Settings changed. Reload before editing.|設定已被修改，請重新讀取後再操作。|การตั้งค่ามีการเปลี่ยนแปลง โปรดโหลดใหม่',
            _ => '未能确认当前设置，请重新读取。|Could not confirm the current setting. Reload to check.|未能確認目前設定，請重新讀取。|ไม่สามารถยืนยันการตั้งค่าได้ โปรดโหลดใหม่',
          }),
        ),
        const SizedBox(height: 16),
        reservationButton(
          _text('重新读取|Reload|重新讀取|โหลดใหม่'),
          _load,
          outline: true,
        ),
      ],
    );
  }
}
