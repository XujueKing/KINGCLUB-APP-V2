import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/king_components.dart';
import '../../auth/domain/auth_repository.dart';
import '../data/procurement_repository.dart';
import 'procurement_page.dart' show procurementText;

/// Store-scoped listing work uses the existing member session and mobile API.
class ProductListingPage extends StatefulWidget {
  const ProductListingPage({super.key, this.storeRef, this.call});
  final String? storeRef;
  final ProcurementCall? call;
  @override
  State<ProductListingPage> createState() => _ProductListingState();
}

class _ProductListingState extends State<ProductListingPage> {
  late final call = widget.call ?? ProcurementRepository.secure().call;
  Map<String, dynamic>? data;
  String? store, error;
  bool busy = false, pendingOnly = true, needsRefresh = false;
  int generation = 0;
  String text(List<String> v) => procurementText(context, v);
  bool flag(dynamic v) => v == true || v == 1;
  bool get direct => flag((data?['listingPermissions'] as Map?)?['direct']);
  List<Map<String, dynamic>> rows(String key) => (data?[key] as List? ?? [])
      .whereType<Map>()
      .map((v) => Map<String, dynamic>.from(v))
      .toList();
  String name(dynamic value) =>
      value is Map ? '${value['zh-CN'] ?? value['en'] ?? ''}' : '';
  @override
  void initState() {
    super.initState();
    store = widget.storeRef;
    load();
  }

  @override
  void dispose() {
    generation++;
    super.dispose();
  }

  Future<void> load() async {
    final g = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final v = await call({
        'action': 'listing_context',
        if (store != null) 'storeRef': store,
      });
      if (!mounted || g != generation) return;
      setState(() {
        data = v;
        store = v['storeRef'] as String?;
        needsRefresh = false;
      });
    } catch (e) {
      if (mounted && g == generation) {
        final denied =
            e is AuthFailure &&
            (e.code == 'INVENTORY_LISTING_FORBIDDEN' ||
                e.code == 'PROCUREMENT_STORE_FORBIDDEN');
        setState(() {
          error = denied
              ? text([
                  '当前账号没有本店商品管理权限',
                  'This account cannot manage products at this store.',
                  '目前帳號沒有本店商品管理權限',
                  'บัญชีนี้ไม่มีสิทธิ์จัดการสินค้าของร้านนี้',
                ])
              : text([
                  '未能读取商品，请点右上角刷新',
                  'Could not load products. Tap refresh to try again.',
                  '未能讀取商品，請點右上角重新整理',
                  'โหลดสินค้าไม่ได้ โปรดแตะรีเฟรชที่มุมขวาบน',
                ]);
          if (denied) data = null;
        });
      }
    } finally {
      if (mounted && g == generation) setState(() => busy = false);
    }
  }

  Future<void> command(Map<String, dynamic> p) async {
    if (busy || needsRefresh || store == null) return;
    final g = generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final v = await call({
        ...p,
        'storeRef': store,
        'requestId': const Uuid().v4(),
      });
      if (!mounted || g != generation) return;
      setState(
        () => data = {...?data, ...v, 'requests': v['listingRequests'] ?? []},
      );
    } catch (_) {
      if (mounted && g == generation) {
        needsRefresh = true;
        setState(
          () => error = text([
            '操作未确认，请刷新查看结果；商品有变化时请退回重新提交',
            'Result not confirmed. Refresh; return changed products for resubmission',
            '操作未確認，請重新整理查看結果；商品有變化時請退回重新提交',
            'ยังยืนยันไม่ได้ กรุณารีเฟรชหรือส่งกลับเพื่อแก้ไข',
          ]),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = rows('products'), requests = rows('requests');
    final permissions = data?['listingPermissions'] as Map?;
    final publisher = data?['partyPublisher'];
    final stores = rows('stores');
    return Scaffold(
      appBar: AppBar(
        leading: KingBackButton(onPressed: () => Navigator.of(context).pop()),
        title: Text(text(['商品上架', 'Product listing', '商品上架', 'จัดการจำหน่าย'])),
        actions: [
          IconButton(
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: data == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  error ??
                      text([
                        '正在读取商品',
                        'Loading products',
                        '正在讀取商品',
                        'กำลังอ่านสินค้า',
                      ]),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
              children: [
                if (stores.length > 1)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: store,
                      items: [
                        for (final s in stores)
                          DropdownMenuItem(
                            value: '${s['storeRef']}',
                            child: Text('${s['name']}'),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (v) {
                              store = v;
                              data = null;
                              load();
                            },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Text(
                            '${text(['待审批', 'Awaiting approval', '待審批', 'รออนุมัติ'])} (${requests.length})',
                          ),
                          selected: pendingOnly,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => pendingOnly = true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ChoiceChip(
                          label: Text(
                            text([
                              '全部商品',
                              'All products',
                              '全部商品',
                              'สินค้าทั้งหมด',
                            ]),
                          ),
                          selected: !pendingOnly,
                          onSelected: busy
                              ? null
                              : (_) => setState(() => pendingOnly = false),
                        ),
                      ),
                    ],
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                if (busy) const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    children: [
                      if (pendingOnly && requests.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(48),
                          child: Center(
                            child: Text(
                              text([
                                '没有待审批的申请',
                                'No pending applications',
                                '沒有待審批的申請',
                                'ไม่มีคำขอรออนุมัติ',
                              ]),
                            ),
                          ),
                        ),
                      if (pendingOnly)
                        for (final r in requests)
                          _requestCard(
                            r,
                            products,
                            flag(permissions?['review']),
                          ),
                      if (!pendingOnly && direct && publisher is Map)
                        _publisherCard(publisher),
                      if (!pendingOnly)
                        for (final p in products)
                          _productCard(
                            p,
                            requests,
                            flag(permissions?['submit']),
                          ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _requestCard(
    Map<String, dynamic> r,
    List<Map<String, dynamic>> products,
    bool review,
  ) {
    final p = products
        .where((p) => p['productRef'] == r['productRef'])
        .firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${name(p?['names'])} ${name(p?['specifications'])}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              flag(r['listed'])
                  ? text(['申请上架', 'Request to list', '申請上架', 'ขอเปิดขาย'])
                  : text(['申请下架', 'Request to delist', '申請下架', 'ขอปิดขาย']),
            ),
            Text('${r['submittedBy'] ?? ''}'),
            if (review)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: busy || needsRefresh
                            ? null
                            : () => command({
                                'action': 'review_listing',
                                'applicationRef': r['applicationRef'],
                                'approved': false,
                              }),
                        child: Text(text(['退回', 'Return', '退回', 'ส่งกลับ'])),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: busy || needsRefresh
                            ? null
                            : () => command({
                                'action': 'review_listing',
                                'applicationRef': r['applicationRef'],
                                'approved': true,
                              }),
                        child: Text(
                          text(['批准生效', 'Approve', '批准生效', 'อนุมัติ']),
                        ),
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

  Widget _publisherCard(Map publisher) {
    final status = publisher['status'];
    final owner = publisher['ownerRef'];
    final storeName = publisher['storeName'];
    final canActivate =
        (status == 'missing' || status == 'draft') &&
        owner is String &&
        owner.isNotEmpty &&
        storeName is String &&
        storeName.isNotEmpty;
    final label = text([
      '启用官方身份',
      'Enable official publishing',
      '啟用官方身分',
      'เปิดใช้การเผยแพร่ในนามร้าน',
    ]);
    final statusText = switch (status) {
      'active' => text(['已启用', 'Enabled', '已啟用', 'เปิดใช้แล้ว']),
      'disabled' => text(['已停用', 'Disabled', '已停用', 'ปิดใช้งาน']),
      _ when canActivate => text([
        '未启用',
        'Not enabled',
        '未啟用',
        'ยังไม่เปิดใช้',
      ]),
      _ => text(['暂不可用', 'Unavailable', '暫不可用', 'ยังไม่พร้อมใช้งาน']),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              text([
                '活动发布身份',
                'Activity publisher',
                '活動發布身分',
                'ผู้เผยแพร่กิจกรรม',
              ]),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              storeName is String && storeName.isNotEmpty
                  ? '$storeName · $statusText'
                  : statusText,
            ),
            if (canActivate)
              FilledButton.tonal(
                onPressed: busy || needsRefresh
                    ? null
                    : () async {
                        final ownerName = publisher['ownerName'] ?? '';
                        final details = text([
                          '$storeName\n负责人 $ownerName（$owner）\n\n启用后，现有负责人可以本店名义发布活动。',
                          '$storeName\nOwner $ownerName ($owner)\n\nThe current owner will be able to publish activities on behalf of this store.',
                          '$storeName\n負責人 $ownerName（$owner）\n\n啟用後，現有負責人可以本店名義發布活動。',
                          '$storeName\nเจ้าของ $ownerName ($owner)\n\nเจ้าของปัจจุบันจะเผยแพร่กิจกรรมในนามร้านนี้ได้',
                        ]);
                        if (await _confirmEnable(label, details) != true ||
                            !mounted) {
                          return;
                        }
                        await command({
                          'action': 'activate_party_publisher',
                          'ownerRef': owner,
                        });
                      },
                child: Text(label),
              ),
          ],
        ),
      ),
    );
  }

  Widget _productCard(
    Map<String, dynamic> p,
    List<Map<String, dynamic>> requests,
    bool submit,
  ) {
    final pending = requests.any((r) => r['productRef'] == p['productRef']);
    final product = '${name(p['names'])} ${name(p['specifications'])}'.trim();
    final listed = flag(p['listed']);
    final listing = SwitchListTile(
      contentPadding: const EdgeInsets.all(16),
      title: Text(product),
      subtitle: Text(
        pending
            ? text([
                '待手机审批，当前状态保持不变',
                'Pending approval; current listing retained',
                '待手機審批，目前狀態保持不變',
                'รออนุมัติ สถานะปัจจุบันคงเดิม',
              ])
            : direct
            ? text([
                '超级管理员直接操作',
                'Superadministrator direct action',
                '超級管理員直接操作',
                'ผู้ดูแลดำเนินการโดยตรง',
              ])
            : text([
                '修改后提交审批',
                'Submit changes for approval',
                '修改後提交審批',
                'ส่งการแก้ไขเพื่ออนุมัติ',
              ]),
      ),
      value: listed,
      onChanged: busy || needsRefresh || pending || !submit
          ? null
          : (v) => command({
              'action': 'set_listing',
              'productRef': p['productRef'],
              'revision': p['revision'],
              'listed': v,
            }),
    );
    if (!direct || !p.containsKey('togetherAllowed')) {
      return Card(child: listing);
    }

    final enabled = flag(p['togetherAllowed']);
    final cents = int.tryParse('${p['priceCents']}');
    final price = cents == null ? '—' : '¥${(cents / 100).toStringAsFixed(2)}';
    final basePrice = text([
      '单桌基准价 $price',
      'Base price per table $price',
      '單桌基準價 $price',
      'ราคาพื้นฐานต่อโต๊ะ $price',
    ]);
    final canEnable = listed && !pending && cents != null;
    return Card(
      child: Column(
        children: [
          listing,
          const Divider(height: 1, indent: 16, endIndent: 16),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            title: Text(
              text([
                '用作活动套餐',
                'Use as activity package',
                '用作活動套餐',
                'ใช้เป็นแพ็กเกจกิจกรรม',
              ]),
            ),
            subtitle: Text(basePrice),
            value: enabled,
            onChanged: busy || needsRefresh || (!enabled && !canEnable)
                ? null
                : (v) async {
                    if (v) {
                      final title = text([
                        '启用活动套餐？',
                        'Enable activity package?',
                        '啟用活動套餐？',
                        'เปิดใช้แพ็กเกจกิจกรรมหรือไม่',
                      ]);
                      if (await _confirmEnable(title, '$product\n$basePrice') !=
                          true) {
                        return;
                      }
                    }
                    if (!mounted) return;
                    await command({
                      'action': 'set_together_package',
                      'productRef': p['productRef'],
                      'revision': p['revision'],
                      'togetherAllowed': v,
                    });
                  },
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmEnable(String title, String details) =>
      showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(details),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: Text(text(['取消', 'Cancel', '取消', 'ยกเลิก'])),
            ),
            FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              child: Text(text(['确认启用', 'Enable', '確認啟用', 'เปิดใช้'])),
            ),
          ],
        ),
      );
}
