import '../../auth/data/auth_repository_provider.dart';
import '../data/secure_together_publication.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_switch.dart';
import '../../../core/session/secure_session_store.dart';
import '../../auth/domain/auth_repository.dart';
import '../data/together_party_draft.dart';
import 'reservation_components.dart';

const _gold = reservationGold;
const _panel = Color(0xff212121);
const _muted = Color(0xffbcb4a9);
const _bold = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w600,
  color: Colors.white,
);
const _divider = Divider(height: 1, color: Color(0x15ffffff));
String _price(int cents) =>
    (cents / 100).toStringAsFixed(cents % 100 == 0 ? 0 : 2);
String _t(BuildContext c, String labels) => reservationText(c, labels);

String _productName(Map row) =>
    [row['name'], if ((row['spec'] ?? '') != '') row['spec']].join(' ');

class _Kit {
  _Kit(this.package, this.items, this.on, [this.names = const {}]);
  final Map<String, String> names;
  bool get local => package.ref.startsWith('local:');
  final TogetherPackage package;
  final Map<String, int> items;
  final bool on;
  String get summary => items.entries
      .map((e) => '${names[e.key] ?? e.key} × ${e.value}')
      .join(' · ');
  Map<String, dynamic> toJson() => {
    'ref': package.ref,
    'name': package.name,
    'price': package.baseTotalMinor,
    'items': items,
    'on': on,
  };
}

class MerchantKits {
  MerchantKits(
    this.store,
    this.name, [
    List<TogetherPackage>? existing,
    SecureTogetherPublication? publication,
  ]) : api =
           publication ?? SecureTogetherPublication.secure(kingclubApiBaseUrl),
       online = [...?existing];
  final String store, name;
  final List<TogetherPackage> online;
  final List<_Kit> _local = [];
  File? _file;
  Future<void> _readLocal() async {
    try {
      final session = await SecureSessionStore().readSession();
      final account = session?['account']?['userAccount'];
      if (account == null) return;
      final dir = await getApplicationSupportDirectory();
      final key = base64Url.encode(utf8.encode('$account:$store'));
      final file = File('${dir.path}/merchant-kits-$key.json');
      final List rows = await file.exists()
          ? jsonDecode(await file.readAsString())
          : [];
      final loaded = [
        for (final row in rows)
          _Kit(
            TogetherPackage(
              ref: row['ref'],
              storeRef: store,
              name: row['name'],
              baseTotalMinor: row['price'],
            ),
            Map<String, int>.from(row['items']),
            false,
          ),
      ];
      _local
        ..clear()
        ..addAll(loaded);
      _file = file;
    } catch (_) {
      _file = null;
    }
  }

  final List<_Kit> _remote = [];
  bool failed = false;
  final SecureTogetherPublication api;
  List<_Kit> get _all => [
    ..._remote,
    ..._local,
    for (final p in online) _Kit(p, {}, true),
  ];
  TogetherPackage? active(String? ref) => _all
      .where((k) => k.on && !k.local && k.package.ref == ref)
      .firstOrNull
      ?.package;

  TogetherPackage _package(Map row) => TogetherPackage(
    ref: row['ref'],
    storeRef: store,
    name: row['name'],
    baseTotalMinor: row['price'],
  );
  _Kit _decode(Map row) {
    final rows = row['items'] as List;
    return _Kit(
      _package(row),
      {for (final x in rows) x['ref']: x['qty']},
      row['listed'] == 1,
      {for (final x in rows) x['ref']: _productName(x)},
    );
  }

  Future<void> read() async {
    try {
      final result = await api.manageKits(store, {'action': 'kitList'});
      final kits = [for (final row in result['items']) _decode(row)];
      final legacy = [for (final row in result['legacy']) _package(row)];
      _remote
        ..clear()
        ..addAll(kits);
      online
        ..clear()
        ..addAll(legacy);
      failed = false;
    } catch (_) {
      failed = true;
      _remote.clear();
    }
  }

  Future<TogetherPackage> _save(_Kit k) async {
    if (k.items.keys.any((ref) => ref.startsWith('local:'))) {
      throw const AuthFailure('KIT_LOCAL', '请移除旧的本机商品，再从门店商品中选择');
    }
    final result = await api.manageKits(store, {
      'action': 'kitSave',
      if (!k.local) 'previousRef': k.package.ref,
      'name': k.package.name,
      'priceCents': k.package.baseTotalMinor,
      'listed': k.on,
      'items': [
        for (final item in k.items.entries)
          {'ref': item.key, 'qty': item.value},
      ],
    });
    final saved = _decode(
      (result['items'] as List).firstWhere(
        (row) => row['ref'] == result['saved'],
      ),
    );
    _remote.removeWhere((v) => v.package.ref == k.package.ref);
    _remote.insert(0, saved);
    if (_local.any((v) => v.package.ref == k.package.ref)) {
      _local.removeWhere((v) => v.package.ref == k.package.ref);
      final file = _file!;
      try {
        final tmp = File('${file.path}.tmp');
        await tmp.writeAsString(jsonEncode(_local), flush: true);
        await tmp.rename(file.path);
      } on FileSystemException {
        // The server save already succeeded. Leave the legacy draft on disk.
      }
    }
    return saved.package;
  }

  Future<TogetherPackage?> _edit(
    BuildContext c, {
    _Kit? kit,
    bool copy = false,
  }) => Navigator.of(c).push<TogetherPackage>(
    MaterialPageRoute(builder: (_) => _Editor(this, kit, copy)),
  );
  Future<void> manage(BuildContext c) =>
      Navigator.of(c)
          .push<void>(MaterialPageRoute(builder: (_) => _Manager(this)));
  Future<({TogetherPackage? value})?> choose(
    BuildContext c,
    TogetherPackage? current,
    bool none,
  ) async {
    final loading = read();
    final action = await _sheet<String>(
      c,
      _t(c, '每桌套餐|Package per table|每桌套餐|แพ็กเกจต่อโต๊ะ'),
      (s) => [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_t(s, '无套餐|No package|無套餐|ไม่มีแพ็กเกจ'), style: _bold),
          trailing: none ? const Icon(Icons.check, color: _gold) : null,
          onTap: () => Navigator.pop(s, 'none'),
        ),
        _divider,
        Flexible(
          child: FutureBuilder(
            future: loading,
            builder: (_, snapshot) => ListView(
              shrinkWrap: true,
              children: [
                if (snapshot.connectionState != ConnectionState.done)
                  Text(_t(s, '正在读取套餐…|Loading packages…|正在讀取套餐…|กำลังโหลด…'))
                else if (failed)
                  Text(
                    _t(
                      s,
                      '读取门店套餐失败，请重新打开|Reopen to retry|讀取失敗，請重新開啟|เปิดใหม่เพื่อลองอีกครั้ง',
                    ),
                  ),
                for (final k in _all.where((k) => k.on && !k.local)) ...[
                  InkWell(
                    onTap: () => Navigator.pop(s, 'pick:${k.package.ref}'),
                    child: _summary(
                      s,
                      k,
                      small: true,
                      selected: k.package.ref == current?.ref,
                    ),
                  ),
                  _divider,
                ],
              ],
            ),
          ),
        ),
        _add(
          _t(s, '创建套餐|Create package|建立套餐|สร้างแพ็กเกจ'),
          () => Navigator.pop(s, 'new'),
        ),
        reservationButton(
          _t(s, '套餐管理|Packages|套餐管理|จัดการแพ็กเกจ'),
          () => Navigator.pop(s, 'manage'),
          outline: true,
        ),
      ],
    );
    if (!c.mounted || action == null) return null;
    if (action == 'none') return (value: null);
    if (action == 'new') {
      await loading;
      if (!c.mounted) return null;
      final fresh = await _edit(c);
      return fresh == null ? null : (value: fresh);
    }
    if (action == 'manage') {
      await manage(c);
      if (!c.mounted) return null;
      return await choose(c, active(current?.ref), none);
    }
    return (value: active(action.substring(5)));
  }
}

Future<T?> _sheet<T>(
  BuildContext c,
  String title,
  List<Widget> Function(BuildContext) items,
) => showModalBottomSheet<T>(
  context: c,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: _panel,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (s) => SafeArea(
    child: Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(s).height * .8),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Center(child: Text(title, style: _bold)),
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  onPressed: () => Navigator.pop(s),
                  icon: const Icon(Icons.close, color: _muted),
                ),
              ),
            ],
          ),
          ...items(s),
        ],
      ),
    ),
  ),
);

Widget _add(String label, VoidCallback tap) => SizedBox(
  width: double.infinity,
  height: 48,
  child: TextButton.icon(
    style: TextButton.styleFrom(foregroundColor: _gold),
    onPressed: tap,
    icon: const Icon(Icons.add, size: 20),
    label: Text(label),
  ),
);
Widget _art(String name, double width, double height) {
  final (file, color) = name.contains('芝华士')
      ? ('chivas_12', 0xff765232)
      : name.contains('轩尼诗')
      ? ('hennessy_vsop', 0xff723c42)
      : name.contains('伏特加')
      ? ('absolut_vodka', 0xff485775)
      : ('', 0xff504639);
  return Container(
    width: width,
    height: height,
    padding: EdgeInsets.all(width * .08),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(width * .15),
      gradient: RadialGradient(
        radius: .88,
        colors: [Color(color), const Color(0xff161618)],
      ),
    ),
    child: file.isEmpty
        ? const Icon(Icons.local_bar_outlined, color: _gold)
        : Image.asset('assets/legacy/ordering/$file.png', fit: BoxFit.contain),
  );
}

Widget _summary(
  BuildContext c,
  _Kit k, {
  bool small = false,
  bool selected = false,
}) => Padding(
  padding: EdgeInsets.symmetric(vertical: small ? 12 : 14),
  child: Row(
    children: [
      _art(
        k.names.values.firstOrNull ??
            k.items.keys.firstOrNull ??
            k.package.name,
        small ? 55 : 82,
        small ? 68 : 97,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(k.package.name, style: _bold),
            if (k.items.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                k.summary,
                maxLines: small ? 3 : 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                text: '¥${_price(k.package.baseTotalMinor)}',
                style: const TextStyle(
                  color: _gold,
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                ),
                children: [
                  TextSpan(
                    text: _t(c, ' / 桌| / table| / 桌| / โต๊ะ'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: _muted,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      if (selected) const Icon(Icons.check, color: _gold, size: 20),
    ],
  ),
);
Widget _page(
  BuildContext c,
  String title,
  Widget body,
  String action,
  VoidCallback? onTap,
) => Scaffold(
  backgroundColor: const Color(0xff111111),
  appBar: kingAppBar(
    context: c,
    title: Text(title),
    centerTitle: true,
    foregroundColor: Colors.white,
  ),
  body: body,
  bottomNavigationBar: SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: reservationButton(action, onTap),
    ),
  ),
);
Widget _box(List<Widget> children) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 14),
  margin: const EdgeInsets.only(bottom: 14),
  decoration: BoxDecoration(
    color: _panel,
    borderRadius: BorderRadius.circular(17),
  ),
  child: Column(children: children),
);
void _notice(BuildContext c, String text) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

class _Manager extends StatefulWidget {
  const _Manager(this.kits);
  final MerchantKits kits;
  @override
  State<_Manager> createState() => _ManagerState();
}

class _ManagerState extends State<_Manager> {
  MerchantKits get kits => widget.kits;
  int tab = 0;
  bool loading = true, failed = false;
  String t(String s) => _t(context, s);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    await Future.wait([kits.read(), kits._readLocal()]);
    failed = kits.failed;
    if (mounted) setState(() => loading = false);
  }

  Future<void> edit([_Kit? kit, bool copy = false]) async {
    await kits._edit(context, kit: kit, copy: copy);
    if (mounted) setState(() => tab = 0);
  }

  Future<void> toggle(_Kit k) async {
    if (k.on &&
        await _sheet<bool>(
              context,
              t('下架套餐|Unlist package|下架套餐|ปิดแพ็กเกจ'),
              (s) => [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    t(
                      '下架「${k.package.name}」后，新活动将无法选择此套餐。已发布的活动不受影响。|New activities will no longer offer this package. Existing activities are unaffected.|下架後新活動無法選擇此套餐，已發佈活動不受影響。|กิจกรรมใหม่จะเลือกแพ็กเกจนี้ไม่ได้ กิจกรรมเดิมไม่เปลี่ยนแปลง',
                    ),
                  ),
                ),
                reservationButton(
                  t('确认下架|Confirm|確認下架|ยืนยัน'),
                  () => Navigator.pop(s, true),
                ),
              ],
            ) !=
            true) {
      return;
    }
    try {
      await kits._save(_Kit(k.package, k.items, !k.on, k.names));
      if (mounted) {
        setState(() {
          if (!k.on) tab = 0;
        });
      }
    } catch (error) {
      if (mounted) {
        _notice(
          context,
          error is AuthFailure
              ? error.message
              : t('保存失败，请重试|Save failed|儲存失敗|บันทึกไม่สำเร็จ'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final list = kits._all;
    final count = list.where((k) => k.on).length;
    final labels = [
      t('全部|All|全部|ทั้งหมด'),
      t('已上架 $count|Listed $count|已上架 $count|เปิด $count'),
      t(
        '已下架 ${list.length - count}|Unlisted ${list.length - count}|已下架 ${list.length - count}|ปิด ${list.length - count}',
      ),
    ];
    final shown = list.where((k) => tab == 0 || k.on == (tab == 1));
    return _page(
      c,
      t('套餐管理|Packages|套餐管理|จัดการแพ็กเกจ'),
      ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child:
                    kits.name
                        .toLowerCase()
                        .replaceAll(' ', '')
                        .contains('kingclub')
                    ? Image.asset(
                        'assets/legacy/aa/kingclub-store.png',
                        width: 32,
                        height: 32,
                      )
                    : const Icon(Icons.storefront, color: _gold),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(kits.name, style: _bold.copyWith(fontSize: 14)),
              ),
              Text(
                t(
                  '共 ${list.length} 个套餐|${list.length} packages|共 ${list.length} 個套餐|${list.length} แพ็กเกจ',
                ),
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              for (int i = 0; i < 3; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => tab = i),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            labels[i],
                            style: TextStyle(
                              color: i == tab ? _gold : _muted,
                              fontWeight: i == tab
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                        Container(
                          height: 2,
                          width: 24,
                          color: i == tab ? _gold : Colors.transparent,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (failed)
            TextButton(
              onPressed: () {
                setState(() => loading = true);
                load();
              },
              child: Text(
                t(
                  '门店套餐读取失败，点击重试|Tap to reload store packages|點擊重新讀取門店套餐|แตะเพื่อโหลดอีกครั้ง',
                ),
              ),
            ),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (shown.isEmpty && !failed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 90),
              child: Column(
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 44,
                    color: _muted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    list.isEmpty
                        ? t('暂无套餐|No packages|暫無套餐|ยังไม่มีแพ็กเกจ')
                        : t('暂无此状态的套餐|No matches|暫無此狀態的套餐|ไม่พบแพ็กเกจ'),
                    style: const TextStyle(color: _muted),
                  ),
                ],
              ),
            ),
          for (final k in shown)
            _box([
              InkWell(
                onTap: k.items.isEmpty ? null : () => edit(k),
                child: _summary(c, k),
              ),
              _divider,
              Row(
                children: [
                  Expanded(
                    child: Text(
                      k.local
                          ? t('● 待同步|● Local draft|● 待同步|● รอซิงค์')
                          : k.on
                          ? t('● 已上架|● Listed|● 已上架|● เปิด')
                          : t('● 已下架|● Unlisted|● 已下架|● ปิด'),
                      style: TextStyle(
                        color: k.on ? const Color(0xff91c4a8) : _muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (k.items.isNotEmpty) ...[
                    for (final link in [
                      (t('复制|Copy|複製|คัดลอก'), () => edit(k, true)),
                      (t('编辑|Edit|編輯|แก้ไข'), () => edit(k)),
                      if (!k.local)
                        (
                          k.on ? t('下架|Unlist|下架|ปิด') : t('上架|List|上架|เปิด'),
                          () => toggle(k),
                        ),
                    ])
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          foregroundColor: _gold,
                        ),
                        onPressed: link.$2,
                        child: Text(link.$1),
                      ),
                  ],
                ],
              ),
            ]),
        ],
      ),
      t('＋ 创建套餐|＋ Create package|＋ 建立套餐|＋ สร้างแพ็กเกจ'),
      loading ? null : () => edit(),
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.kits, this.kit, this.copy);
  final MerchantKits kits;
  final _Kit? kit;
  final bool copy;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  MerchantKits get kits => widget.kits;
  _Kit? get original => widget.kit;
  bool get creating => original == null || widget.copy;
  String t(String s) => _t(context, s);
  late final name = TextEditingController(
    text: widget.copy
        ? '${String.fromCharCodes(original!.package.name.runes.take(19))}（副本）'
        : original?.package.name,
  );
  late final price = TextEditingController(
    text: original == null ? '' : _price(original!.package.baseTotalMinor),
  );
  late bool on = original?.on ?? true;
  late final names = <String, String>{
    ...?original?.names,
    if (original?.local == true)
      for (final label in original!.items.keys) 'local:$label': label,
  };
  late Map<String, int> items = {
    if (original != null)
      for (final entry in original!.items.entries)
        (original!.local ? 'local:${entry.key}' : entry.key): entry.value,
  };
  Map<String, String>? goods;
  bool saving = false;
  @override
  void dispose() {
    name.dispose();
    price.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final title = name.text.trim();
    final amount = TogetherPartyDraft.parseMoney(price.text);
    if (title.isEmpty ||
        title == '无套餐' ||
        title == t('无套餐|No package|無套餐|ไม่มีแพ็กเกจ')) {
      return _notice(
        context,
        t('请填写有效的套餐名称|Enter a valid name|請填寫有效的套餐名稱|ระบุชื่อแพ็กเกจ'),
      );
    }
    if (kits._all.any(
      (k) =>
          k.package.name == title &&
          (creating || k.package.ref != original!.package.ref),
    )) {
      return _notice(
        context,
        t('套餐名称已存在|Name already used|套餐名稱已存在|ใช้ชื่อนี้แล้ว'),
      );
    }
    if (amount == null || amount < 1 || amount > 100000000) {
      return _notice(
        context,
        t(
          '请填写有效的每桌售价，最多两位小数|Enter a positive price with up to two decimals|請填寫有效售價，最多兩位小數|ระบุราคาไม่เกินสองตำแหน่งทศนิยม',
        ),
      );
    }
    if (items.isEmpty) {
      return _notice(
        context,
        t(
          '请至少添加一种商品|Add at least one item|請至少新增一種商品|เพิ่มสินค้าอย่างน้อยหนึ่งรายการ',
        ),
      );
    }
    setState(() => saving = true);
    final p = TogetherPackage(
      ref: creating ? 'local:new' : original!.package.ref,
      storeRef: kits.store,
      name: title,
      baseTotalMinor: amount,
    );
    try {
      final saved = await kits._save(_Kit(p, items, on, names));
      if (mounted) Navigator.pop(context, on ? saved : null);
    } catch (error) {
      if (mounted) {
        setState(() => saving = false);
        _notice(
          context,
          error is AuthFailure
              ? error.message
              : t('保存失败，请重试|Save failed|儲存失敗|บันทึกไม่สำเร็จ'),
        );
      }
    }
  }

  Widget line(Map<String, int> selection, String label, StateSetter update) {
    final n = selection[label] ?? 0;
    Widget step(int by) => IconButton.filled(
      tooltip: by > 0 ? t('增加|Add|增加|เพิ่ม') : t('减少|Remove|減少|ลด'),
      style: IconButton.styleFrom(
        backgroundColor: by > 0 ? _gold : const Color(0xff37322d),
        foregroundColor: by > 0 ? Colors.black : _gold,
        minimumSize: const Size.square(30),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      onPressed: by > 0 && (n >= 999 || (n == 0 && selection.length >= 50))
          ? null
          : () => update(() {
              if (n + by == 0) {
                selection.remove(label);
              } else {
                selection[label] = n + by;
              }
            }),
      icon: Icon(by > 0 ? Icons.add : Icons.remove, size: 18),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          _art(names[label] ?? label, 45, 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  names[label] ?? label,
                  style: _bold.copyWith(fontSize: 14),
                ),
              ],
            ),
          ),
          if (n > 0) ...[
            step(-1),
            Text('$n', style: _bold.copyWith(fontSize: 14)),
          ],
          step(1),
        ],
      ),
    );
  }

  Future<void> pick() async {
    final selected = {...items};
    final fetch = goods == null
        ? kits.api.manageKits(kits.store, {'action': 'kitGoods'}).then((data) {
            final result = <String, String>{};
            for (final r in data['items']) {
              names[r['ref']] = _productName(r);
              result[r['ref']] = names[r['ref']]!;
            }
            return goods = result;
          })
        : Future.value(goods);
    final done = await _sheet<bool>(
      context,
      t('选择本店商品|Store products|選擇本店商品|เลือกสินค้า'),
      (s) => [
        Flexible(
          child: FutureBuilder(
            future: fetch,
            builder: (c, snapshot) {
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    t(
                      '读取商品失败，请检查商品管理权限后重试|Check product permissions and retry|請檢查商品管理權限後重試|ตรวจสอบสิทธิ์จัดการสินค้า',
                    ),
                  ),
                );
              }
              if (goods == null) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                );
              }
              if (goods!.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    t('本店暂无上架商品|No listed products|本店暫無上架商品|ยังไม่มีสินค้า'),
                  ),
                );
              }
              final labels = goods!.keys.toList();
              return StatefulBuilder(
                builder: (c, update) => ListView.separated(
                  shrinkWrap: true,
                  itemCount: labels.length,
                  separatorBuilder: (_, _) => _divider,
                  itemBuilder: (_, i) => line(selected, labels[i], update),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        reservationButton(
          t('确认选择|Confirm|確認選擇|ยืนยัน'),
          () => Navigator.pop(s, true),
        ),
      ],
    );
    if (mounted && done == true) setState(() => items = selected);
  }

  Widget field(
    String label,
    String hint,
    TextEditingController ctrl, {
    bool money = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(color: _muted, fontSize: 14)),
      const SizedBox(height: 7),
      TextField(
        controller: ctrl,
        maxLength: money ? 10 : 24,
        style: const TextStyle(color: Colors.white, fontSize: 15),
        keyboardType: money
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          counterText: '',
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38),
          filled: true,
          fillColor: const Color(0xff2e2c29),
          contentPadding: const EdgeInsets.all(13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext c) {
    final create = t('创建套餐|Create package|建立套餐|สร้างแพ็กเกจ');
    final n = items.length, q = items.values.fold(0, (a, b) => a + b);
    return _page(
      c,
      creating ? create : t('编辑套餐|Edit package|編輯套餐|แก้ไขแพ็กเกจ'),
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(t('基本信息|Basic details|基本資訊|ข้อมูลพื้นฐาน'), style: _bold),
          const SizedBox(height: 12),
          _box([
            const SizedBox(height: 14),
            field(
              t('套餐名称|Package name|套餐名稱|ชื่อแพ็กเกจ'),
              t('例如，周五微醺套餐|e.g. Friday special|例如，週五微醺套餐|เช่น ชุดวันศุกร์'),
              name,
            ),
            const SizedBox(height: 14),
            field(
              t('每桌售价（元）|Price per table (¥)|每桌售價（元）|ราคาต่อโต๊ะ (¥)'),
              '0.00',
              price,
              money: true,
            ),
            const SizedBox(height: 14),
          ]),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  t('每桌商品|Items per table|每桌商品|สินค้าต่อโต๊ะ'),
                  style: _bold,
                ),
              ),
              Text(
                t(
                  '$n 种 · $q 件|$n types · $q items|$n 種 · $q 件|$n ชนิด · $q ชิ้น',
                ),
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _box([
            if (items.keys.any((key) => key.startsWith('local:')))
              Text(
                t(
                  '旧套餐未记录商品编号，请移除旧商品并重新选择门店商品。|Remove local items and select store products before saving.|請移除舊商品並重新選擇門店商品。|นำสินค้าเดิมออกและเลือกสินค้าจากร้านอีกครั้ง',
                ),
                style: const TextStyle(color: _gold),
              ),
            for (final label in items.keys) ...[
              line(items, label, setState),
              _divider,
            ],
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xff79664e)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: _add(t('添加商品|Add items|新增商品|เพิ่มสินค้า'), pick),
            ),
            const SizedBox(height: 14),
          ]),
          _box([
            Row(
              children: [
                Expanded(
                  child: Text(
                    t(
                      '上架到活动套餐库|List in activity packages|上架到活動套餐庫|เปิดใช้ในกิจกรรม',
                    ),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                KingSwitch(value: on, onChanged: (v) => setState(() => on = v)),
              ],
            ),
          ]),
          Text(
            t(
              '上架后，发布活动时可在「每桌套餐」中选择。|Listed packages are available when publishing.|上架後可在每桌套餐中選擇。|เลือกแพ็กเกจที่เปิดเมื่อสร้างกิจกรรม',
            ),
            style: const TextStyle(color: _muted, fontSize: 12, height: 1.6),
          ),
        ],
      ),
      creating ? create : t('保存修改|Save changes|儲存修改|บันทึก'),
      saving ? null : save,
    );
  }
}
