import 'party_publisher_page.dart';

import 'dart:convert';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart' show FluwxCancelable;
import 'package:uuid/uuid.dart';

import '../../commerce/data/ios_wechat_payment.dart';
import '../data/monthly_contracts.dart';
import '../data/reservation_products.dart';
import 'reservation_components.dart';
import 'contract_fund_evidence_page.dart';

String contractStatus(BuildContext c, Map<String, dynamic> item) =>
    reservationText(c, switch (item['status']) {
      'draft' => '草稿|Draft|草稿|ฉบับร่าง',
      'published' when reservationFlag(item['canClaim']) =>
        '可领取|Available|可領取|รับได้',
      'published' => '已发布|Published|已發布|เผยแพร่แล้ว',
      'funding' => '待资金确认|Awaiting funds|待資金確認|รอยืนยันเงิน',
      'active' => '已签约|Signed|已簽約|ลงนามแล้ว',
      _ => '已撤回|Withdrawn|已撤回|ถอนแล้ว',
    });

class MonthlyContractsPage extends StatefulWidget {
  const MonthlyContractsPage({super.key, this.storeRef, this.call});
  final String? storeRef;
  final ReservationCall? call;
  @override
  State<MonthlyContractsPage> createState() => _MonthlyContractsState();
}

class _MonthlyContractsState extends State<MonthlyContractsPage> {
  ReservationCall get call => widget.call ?? callMonthlyContracts;
  Map<String, dynamic>? _data;
  String? _error, _requestKey, _requestId;
  bool _busy = false;
  int _page = 0;
  bool get management => widget.storeRef != null;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await call({
        'action': management ? 'workspace' : 'mine',
        if (management) 'storeRef': widget.storeRef,
        'page': _page,
      });
      if (mounted) setState(() => _data = r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mutate(Map<String, dynamic> contract, String action) async {
    final key = '$action:${contract['ref']}:${contract['version']}';
    if (_requestKey != key) {
      _requestKey = key;
      _requestId = const Uuid().v4();
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await call({
        'action': action,
        'storeRef': widget.storeRef,
        'contractRef': contract['ref'],
        'expectedVersion': contract['version'],
        'requestId': _requestId,
      });
      if (mounted) {
        setState(() {
          _data = r;
          _page = 0;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit([Map<String, dynamic>? contract]) async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => MonthlyContractEditorPage(
          workspace: _data!,
          storeRef: widget.storeRef!,
          contract: contract,
          call: call,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _data = result;
        _page = 0;
      });
    }
  }

  @override
  Widget build(BuildContext c) => reservationScaffold(
    c,
    title: reservationText(
      c,
      management
          ? '卡座签约任务|Table contract tasks|卡座簽約任務|งานสัญญาโต๊ะ'
          : '我的签约卡座|My contracted tables|我的簽約卡座|โต๊ะตามสัญญาของฉัน',
    ),
    body: RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          if (management && _data != null) ...[
            Text(_data!['store']['name'], style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 16),
            reservationButton(
              reservationText(
                c,
                '新增整月签约任务|New monthly contract|新增整月簽約任務|เพิ่มสัญญารายเดือน',
              ),
              _busy ? null : () => _edit(),
            ),
            const SizedBox(height: 20),
          ],
          for (final item in reservationRows(_data?['items']))
            reservationPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['title'],
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${item['storeName']} · ${item['tableName']} · ${item['month']}',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    contractStatus(c, item),
                    style: const TextStyle(color: reservationGold),
                  ),
                  const SizedBox(height: 16),
                  reservationButton(
                    reservationText(c, '查看合同|View contract|查看合同|ดูสัญญา'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => MonthlyContractDetailPage(
                          contractRef: item['ref'],
                          call: call,
                        ),
                      ),
                    ),
                  ),
                  if (management && item['status'] == 'draft') ...[
                    const SizedBox(height: 12),
                    reservationButton(
                      reservationText(c, '编辑条款|Edit terms|編輯條款|แก้ไขเงื่อนไข'),
                      _busy ? null : () => _edit(item),
                      outline: true,
                    ),
                    const SizedBox(height: 12),
                    reservationButton(
                      reservationText(
                        c,
                        '发布到任务大厅|Publish to task hall|發布到任務大廳|เผยแพร่ในศูนย์งาน',
                      ),
                      _busy ? null : () => _mutate(item, 'publish'),
                    ),
                  ],
                  if (management &&
                      ['draft', 'published'].contains(item['status'])) ...[
                    const SizedBox(height: 12),
                    reservationButton(
                      reservationText(c, '撤回任务|Withdraw task|撤回任務|ถอนงาน'),
                      _busy ? null : () => _mutate(item, 'withdraw'),
                      outline: true,
                    ),
                  ],
                ],
              ),
            ),
          if (_data != null && reservationRows(_data!['items']).isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  reservationText(
                    c,
                    '暂无签约卡座|No table contracts|暫無簽約卡座|ยังไม่มีสัญญาโต๊ะ',
                  ),
                ),
              ),
            ),
          if (_page > 0)
            reservationButton(
              reservationText(c, '上一页|Previous|上一頁|ก่อนหน้า'),
              _busy
                  ? null
                  : () {
                      _page--;
                      _load();
                    },
              outline: true,
            ),
          if (reservationFlag(_data?['hasMore']))
            reservationButton(
              reservationText(c, '下一页|Next|下一頁|ถัดไป'),
              _busy
                  ? null
                  : () {
                      _page++;
                      _load();
                    },
            ),
        ],
      ),
    ),
  );
}

class MonthlyContractEditorPage extends StatefulWidget {
  const MonthlyContractEditorPage({
    super.key,
    required this.workspace,
    required this.storeRef,
    required this.call,
    this.contract,
  });
  final Map<String, dynamic> workspace;
  final String storeRef;
  final ReservationCall call;
  final Map<String, dynamic>? contract;
  @override
  State<MonthlyContractEditorPage> createState() =>
      _MonthlyContractEditorState();
}

class _MonthlyContractEditorState extends State<MonthlyContractEditorPage> {
  late final _title = TextEditingController(
    text: widget.contract?['title'] ?? '',
  );
  late final _description = TextEditingController(
    text: widget.contract?['description'] ?? '',
  );
  late final _guarantee = TextEditingController(
    text: reservationMoney(widget.contract?['guaranteeCents'] ?? '0')
        .replaceAll(',', ''),
  );
  late final _contractAmount = TextEditingController(
    text: reservationMoney(widget.contract?['contractCents'] ?? '0')
        .replaceAll(',', ''),
  );
  late final _bookings = TextEditingController(
    text: '${widget.contract?['goalBookings'] ?? 0}',
  );
  late final _revenue = TextEditingController(
    text: reservationMoney(widget.contract?['goalRevenueCents'] ?? '0')
        .replaceAll(',', ''),
  );
  late final _rate = TextEditingController(
    text: widget.contract?['organizerBps'] == null
        ? ''
        : '${(widget.contract!['organizerBps'] as num) / 100}',
  );
  late String? _table = widget.contract?['tableRef'];
  late String _month = widget.contract?['month'] ?? _months.first,
      _collector = widget.contract?['collector'] ?? 'store',
      _mode = widget.contract?['goalMode'] ?? 'all';
  final _ref = const Uuid().v4();
  String? _error, _digest, _request;
  bool _busy = false;
  List<String> get _months => List.generate(24, (i) {
    final d = DateTime(DateTime.now().year, DateTime.now().month + i + 1);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  });
  @override
  void dispose() {
    for (final t in [
      _title,
      _description,
      _guarantee,
      _contractAmount,
      _bookings,
      _revenue,
      _rate,
    ]) {
      t.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool money = false,
    bool integer = false,
    int? maxLength,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: TextField(
      controller: controller,
      maxLength: maxLength,
      minLines: lines,
      maxLines: lines,
      keyboardType: money
          ? const TextInputType.numberWithOptions(decimal: true)
          : integer
          ? TextInputType.number
          : lines > 1
          ? TextInputType.multiline
          : TextInputType.text,
      inputFormatters: integer
          ? [FilteringTextInputFormatter.digitsOnly]
          : money
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))]
          : null,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xff303030),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(lines > 1 ? 16 : 26),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(lines > 1 ? 16 : 26),
          borderSide: BorderSide.none,
        ),
        counterText: '',
      ),
    ),
  );
  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final g = reservationAmountInput(_guarantee.text),
        v = reservationAmountInput(_contractAmount.text),
        rev = reservationAmountInput(_revenue.text),
        b = int.tryParse(_bookings.text),
        percent = _rate.text.trim().isEmpty
            ? null
            : reservationAmountInput(_rate.text);
    if (_table == null ||
        _title.text.trim().isEmpty ||
        _description.text.trim().isEmpty ||
        g == null ||
        v == null ||
        rev == null ||
        b == null ||
        b < 0 ||
        b > 100000 ||
        (_rate.text.trim().isNotEmpty &&
            (percent == null || percent < 600 || percent > 2000)) ||
        ((g + v) > 0 && b == 0 && rev == 0)) {
      setState(
        () => _error = reservationText(
          context,
          '请填写位置、规则和有效目标；自定比例为6%–20%。|Complete the position, rules and valid targets; rate must be 6%–20%.|請填寫位置、規則和有效目標；自定比例為6%–20%。|ระบุโต๊ะ กฎ และเป้าหมาย อัตราต้อง 6%–20%',
        ),
      );
      return;
    }
    final p = <String, dynamic>{
      'action': 'save',
      'storeRef': widget.storeRef,
      'contractRef': widget.contract?['ref'] ?? _ref,
      'expectedVersion': widget.contract?['version'] ?? 0,
      'tableRef': _table,
      'month': _month,
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'guaranteeCents': g,
      'contractCents': v,
      'collector': _collector,
      'goalBookings': b,
      'goalRevenueCents': rev,
      'goalMode': _mode,
      'organizerBps': percent,
    };
    final digest = jsonEncode(p);
    if (_digest != digest) {
      _digest = digest;
      _request = const Uuid().v4();
    }
    p['requestId'] = _request;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.call(p);
      if (mounted) Navigator.pop(context, r);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => reservationScaffold(
    c,
    title: reservationText(
      c,
      '整月签约任务|Monthly table task|整月簽約任務|งานสัญญารายเดือน',
    ),
    body: ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(c).bottom + 100,
      ),
      children: [
        _field(
          reservationText(c, '任务名称|Task title|任務名稱|ชื่องาน'),
          _title,
          maxLength: 80,
        ),
        reservationPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reservationText(c, '编号位置|Numbered position|編號位置|โต๊ะที่ระบุ'),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: reservationRows(widget.workspace['tables'])
                    .map(
                      (t) => ChoiceChip(
                        label: Text('${t['name']} · ${t['capacity']}'),
                        selected: _table == t['ref'],
                        onSelected: _busy
                            ? null
                            : (_) => setState(() => _table = t['ref']),
                      ),
                    )
                    .toList(),
              ),
              DropdownButtonFormField<String>(
                initialValue: _month,
                decoration: InputDecoration(
                  labelText: reservationText(
                    c,
                    '独占月份|Exclusive month|獨占月份|เดือนที่ผูกขาด',
                  ),
                ),
                items: ({_month, ..._months})
                    .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                    .toList(),
                onChanged: _busy ? null : (v) => setState(() => _month = v!),
              ),
              const SizedBox(height: 12),
              Text(
                '${reservationText(c, '门店时区|Store timezone|門店時區|เขตเวลาร้าน')} · ${widget.workspace['store']['timeZone']}',
                style: const TextStyle(color: Colors.white60),
              ),
            ],
          ),
        ),
        _field(
          reservationText(
            c,
            '履约规则与介绍|Performance rules|履約規則與介紹|กฎการปฏิบัติงาน',
          ),
          _description,
          maxLength: 2000,
          lines: 4,
        ),
        _field(
          reservationText(
            c,
            '保证金（CNY，0为无保证金）|Guarantee (CNY, 0 for none)|保證金（CNY，0為無保證金）|เงินประกัน (CNY, 0 ไม่มี)',
          ),
          _guarantee,
          money: true,
        ),
        _field(
          reservationText(
            c,
            '承包资金（CNY）|Contract funds (CNY)|承包資金（CNY）|เงินสัญญา (CNY)',
          ),
          _contractAmount,
          money: true,
        ),
        reservationPanel(
          Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _collector,
                decoration: InputDecoration(
                  labelText: reservationText(
                    c,
                    '资金收取方|Fund collector|資金收取方|ผู้รับเงิน',
                  ),
                ),
                items: ['store', 'platform']
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(
                          reservationText(
                            c,
                            s == 'store'
                                ? '商家|Merchant|商家|ร้านค้า'
                                : '平台|Platform|平台|แพลตฟอร์ม',
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _collector = v!),
              ),
              const SizedBox(height: 16),
              Text(
                reservationText(
                  c,
                  '保证金与承包资金分别记账，两项均按合同目标条件退回。有资金的签约支付正在接通，当前可先保存和发布条款。|Both funds are recorded separately and returned according to targets. Funded signing is being connected; terms can be saved and published.|保證金與承包資金分別記帳，兩項均按合同目標條件退回。有資金的簽約支付正在接通，當前可先保存和發布條款。|เงินทั้งสองบันทึกแยกกันและคืนตามเป้าหมาย กำลังเชื่อมการชำระเงินสัญญา บันทึกและเผยแพร่เงื่อนไขได้',
                ),
                style: const TextStyle(color: Colors.white60, height: 1.5),
              ),
            ],
          ),
        ),
        _field(
          reservationText(
            c,
            '有效订台次数目标（0不启用）|Valid table bookings target (0 disables)|有效訂台次數目標（0不啟用）|จำนวนจองที่สำเร็จ (0 ปิด)',
          ),
          _bookings,
          integer: true,
        ),
        _field(
          reservationText(
            c,
            '营业收入目标（CNY，0不启用）|Revenue target (CNY, 0 disables)|營業收入目標（CNY，0不啟用）|เป้ารายได้ (CNY, 0 ปิด)',
          ),
          _revenue,
          money: true,
        ),
        reservationPanel(
          Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _mode,
                decoration: InputDecoration(
                  labelText: reservationText(
                    c,
                    '目标达成条件|Target rule|目標達成條件|กฎเป้าหมาย',
                  ),
                ),
                items: ['all', 'any']
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(
                          reservationText(
                            c,
                            s == 'all'
                                ? '所有启用目标均达成|All enabled targets|所有啟用目標均達成|ทุกเป้าหมาย'
                                : '任一启用目标达成|Any enabled target|任一啟用目標達成|เป้าหมายใดก็ได้',
                          ),
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _busy ? null : (v) => setState(() => _mode = v!),
              ),
              const SizedBox(height: 16),
              Text(
                reservationText(
                  c,
                  '收入以已核销的微信、平台现金消费扣除退款计算；订台次数按已核销的不同编号活动场次计算，未付款、未入场不算。|Revenue is admitted WeChat/platform cash net of refunds; bookings count distinct admitted table events. Unpaid or unredeemed orders do not count.|收入以已核銷的微信、平台現金消費扣除退款計算；訂台次數按已核銷的不同編號活動場次計算，未付款、未入場不算。|รายได้คือเงิน WeChat/แพลตฟอร์มที่เข้างานแล้วหักคืนเงิน นับงานโต๊ะที่เข้างานแล้วเท่านั้น',
                ),
                style: const TextStyle(color: Colors.white60, height: 1.5),
              ),
            ],
          ),
        ),
        _field(
          reservationText(
            c,
            '带局比例（%，留空按等级）|Hosting rate (%, blank for level)|帶局比例（%，留空按等級）|อัตราเจ้าภาพ (%, ว่างตามระดับ)',
          ),
          _rate,
          money: true,
        ),
        if (_error != null)
          Text(_error!, style: const TextStyle(color: Colors.redAccent)),
      ],
    ),
    bottom: reservationButton(
      reservationText(
        c,
        _busy
            ? '保存中…|Saving…|保存中…|กำลังบันทึก…'
            : '保存草稿|Save draft|保存草稿|บันทึกฉบับร่าง',
      ),
      _busy ? null : _save,
    ),
  );
}

class MonthlyContractDetailPage extends StatefulWidget {
  const MonthlyContractDetailPage({
    super.key,
    required this.contractRef,
    this.call,
    this.fundCall,
  });
  final String contractRef;
  final ReservationCall? call;
  final ReservationCall? fundCall;
  @override
  State<MonthlyContractDetailPage> createState() =>
      _MonthlyContractDetailState();
}

class _MonthlyContractDetailState extends State<MonthlyContractDetailPage>
    with WidgetsBindingObserver {
  ReservationCall get call => widget.call ?? callMonthlyContracts;
  ReservationCall get fundCall => widget.fundCall ?? callContractFunds;
  Map<String, dynamic>? _item;
  String? _error, _request;
  bool _busy = false, _accepted = false, _reading = false, _foreground = true;
  final _fundRequests = <String, String>{};
  int _generation = 0;
  Timer? _poll;
  FluwxCancelable? _wechatReturn;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        IosWechatPayment.enabled) {
      _wechatReturn = IosWechatPayment.onReturn(_checkPendingPayment);
    }
    _poll = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_foreground &&
          !_busy &&
          mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          (_item?['status'] == 'funding' ||
              reservationRows(_item?['funds'])
                  .any((f) => f['status'] == 'refund_pending'))) {
        _load(quiet: true);
      }
    });
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _wechatReturn?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _checkPendingPayment();
  }

  Future<void> _load({bool quiet = false}) async {
    if (_reading || (quiet && _busy)) return;
    _reading = true;
    if (!quiet) {
      setState(() {
        _busy = true;
        _error = null;
      });
    }
    final generation = _generation;
    try {
      final r = await call({
        'action': 'detail',
        'contractRef': widget.contractRef,
      });
      if (mounted && generation == _generation) setState(() => _applyDetail(r));
    } catch (e) {
      if (mounted && !quiet) setState(() => _error = e.toString());
    } finally {
      _reading = false;
      if (mounted && !quiet) setState(() => _busy = false);
    }
  }

  void _applyDetail(Map<String, dynamic> result) {
    _item = reservationRows(result['items']).single;
    for (final fund in reservationRows(_item?['funds'])) {
      if (fund['status'] == 'due') {
        _fundRequests.remove('payment:${fund['ref']}');
      }
    }
  }

  Future<void> _checkPendingPayment() async {
    if (!mounted || _busy) return;
    final paying = reservationRows(_item?['funds'])
        .where((f) => f['status'] == 'paying');
    if (paying.isNotEmpty) {
      await _fundAction({
        'action': 'payment',
        'operation': 'query',
        'fundRef': paying.first['ref'],
      });
    } else {
      await _load(quiet: true);
    }
  }

  Future<void> _fundAction(Map<String, dynamic> input) async {
    if (_busy) return;
    _generation++;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final key =
          '${input['action']}:${input['fundRef'] ?? widget.contractRef}';
      final request =
          input['operation'] == 'prepare' ||
          input['operation'] == 'request' ||
          input['action'] == 'complete';
      if (input['action'] == 'payment' &&
          input['operation'] == 'prepare' &&
          (kIsWeb ||
              (defaultTargetPlatform != TargetPlatform.android &&
                  defaultTargetPlatform != TargetPlatform.iOS))) {
        throw StateError('请在手机APP使用微信支付');
      }
      if (input['action'] == 'payment' &&
          input['operation'] == 'prepare' &&
          !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.iOS &&
          !await IosWechatPayment.prepare()) {
        throw StateError('请先安装微信，再继续付款');
      }
      final result = await fundCall({
        ...input,
        if (request)
          'requestId': _fundRequests.putIfAbsent(key, () => const Uuid().v4()),
      });
      if (!mounted) return;
      setState(() => _applyDetail(result));
      final payment = result['payment'];
      if (payment is Map) {
        final values = payment.map((k, v) => MapEntry('$k', '$v'));
        final launched = defaultTargetPlatform == TargetPlatform.iOS
            ? await IosWechatPayment.pay(values)
            : await const MethodChannel('kingclub/wechat-payment')
                  .invokeMethod<bool>('pay', values);
        if (mounted) {
          setState(
            () => _error = launched == true
                ? '请在微信完成付款，返回后自动核对结果'
                : '未能打开微信，请查询或取消原付款后重试',
          );
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recordFund(Map<String, dynamic> fund, bool returning) async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => ContractFundEvidencePage(
          fund: fund,
          returning: returning,
          call: fundCall,
        ),
      ),
    );
    if (mounted && result != null) {
      _generation++;
      setState(() => _applyDetail(result));
    }
  }

  Widget _fundPanel(BuildContext c, Map<String, dynamic> fund) =>
      reservationPanel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              reservationText(
                c,
                fund['purpose'] == 'guarantee'
                    ? '保证金|Guarantee|保證金|เงินประกัน'
                    : '承包资金|Contract funds|承包資金|เงินสัญญา',
              ),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            reservationRow('CNY', reservationMoney(fund['amountCents'])),
            reservationRow(
              reservationText(c, '状态|Status|狀態|สถานะ'),
              contractFundStatus(c, fund['status']),
            ),
            if (fund['channel'] != null)
              reservationRow(
                reservationText(c, '原渠道|Original channel|原渠道|ช่องทางเดิม'),
                contractFundChannel(c, fund['channel']),
              ),
            if (fund['proofRef'] != null)
              reservationRow(
                reservationText(c, '收款凭证|Receipt evidence|收款憑證|หลักฐานรับ'),
                fund['proofRef'],
              ),
            if (fund['refundProofRef'] != null)
              reservationRow(
                reservationText(c, '退回凭证|Return evidence|退回憑證|หลักฐานคืน'),
                fund['refundProofRef'],
              ),
            if (reservationFlag(fund['canPay'])) ...[
              const SizedBox(height: 16),
              reservationButton(
                reservationText(
                  c,
                  fund['status'] == 'paying'
                      ? '继续原微信付款|Continue original WeChat payment|繼續原微信付款|ชำระ WeChat เดิมต่อ'
                      : '微信支付|Pay with WeChat|微信支付|ชำระ WeChat',
                ),
                _busy
                    ? null
                    : () => _fundAction({
                        'action': 'payment',
                        'operation': 'prepare',
                        'fundRef': fund['ref'],
                      }),
              ),
              if (fund['status'] == 'paying') ...[
                const SizedBox(height: 12),
                reservationButton(
                  reservationText(
                    c,
                    '核对原付款|Check original payment|核對原付款|ตรวจชำระเดิม',
                  ),
                  _busy
                      ? null
                      : () => _fundAction({
                          'action': 'payment',
                          'operation': 'query',
                          'fundRef': fund['ref'],
                        }),
                  outline: true,
                ),
                const SizedBox(height: 12),
                reservationButton(
                  reservationText(
                    c,
                    '取消原付款|Cancel original payment|取消原付款|ยกเลิกชำระเดิม',
                  ),
                  _busy
                      ? null
                      : () => _fundAction({
                          'action': 'payment',
                          'operation': 'cancel',
                          'fundRef': fund['ref'],
                        }),
                  outline: true,
                ),
              ],
            ],
            if (reservationFlag(fund['canRecord'])) ...[
              const SizedBox(height: 16),
              reservationButton(
                reservationText(
                  c,
                  '登记线下收款|Record offline receipt|登記線下收款|บันทึกรับออฟไลน์',
                ),
                _busy ? null : () => _recordFund(fund, false),
                outline: true,
              ),
            ],
            if (reservationFlag(fund['canRefund']) &&
                fund['status'] == 'paid') ...[
              const SizedBox(height: 16),
              reservationButton(
                reservationText(
                  c,
                  '申请原渠道退回|Request original-channel return|申請原渠道退回|ขอคืนช่องทางเดิม',
                ),
                _busy
                    ? null
                    : () => _fundAction({
                        'action': 'refund',
                        'operation': 'request',
                        'fundRef': fund['ref'],
                      }),
              ),
            ],
            if (reservationFlag(fund['canReturn'])) ...[
              const SizedBox(height: 16),
              reservationButton(
                reservationText(
                  c,
                  '登记原渠道退回凭证|Record original-channel return|登記原渠道退回憑證|บันทึกคืนช่องทางเดิม',
                ),
                _busy ? null : () => _recordFund(fund, true),
                outline: true,
              ),
            ],
            if (fund['status'] == 'refund_pending' &&
                fund['channel'] == 'wechat') ...[
              const SizedBox(height: 16),
              reservationButton(
                reservationText(
                  c,
                  '核对原退款|Check original refund|核對原退款|ตรวจคืนเงินเดิม',
                ),
                _busy
                    ? null
                    : () => _fundAction({
                        'action': 'refund',
                        'operation': 'query',
                        'fundRef': fund['ref'],
                      }),
                outline: true,
              ),
            ],
          ],
        ),
      );

  Future<void> _claim() async {
    if (!_accepted || _item == null) return;
    _generation++;
    _request ??= const Uuid().v4();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await call({
        'action': 'claim',
        'contractRef': widget.contractRef,
        'requestId': _request,
        'expectedVersion': _item!['version'],
        'termsHash': _item!['termsHash'],
        'acceptedTerms': true,
      });
      if (mounted) setState(() => _applyDetail(r));
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _signingNotice(BuildContext c, Map<String, dynamic> item) {
    final reasons = [
      if (item['tableAvailable'] case false || 0)
        reservationText(
          c,
          '该桌位已不可用，请联系门店负责人核对。|This table is unavailable. Please check with the store owner.|該桌位已不可用，請聯絡門店負責人核對。|โต๊ะนี้ไม่พร้อมใช้งาน โปรดติดต่อเจ้าของร้าน',
        ),
      if (item['commissionConfigured'] case false || 0)
        reservationText(
          c,
          '需门店负责人先完成派对佣金设置。|The store owner needs to set up party commissions first.|需門店負責人先完成派對佣金設定。|เจ้าของร้านต้องตั้งค่าคอมมิชชันปาร์ตี้ก่อน',
        ),
      if (item['fundingAvailable'] case false || 0) ...[
        if (reservationCents(item['guaranteeCents']) > 0)
          reservationText(
            c,
            '保证金支付尚未开通。|Guarantee payments are not yet available.|保證金支付尚未開通。|ยังไม่เปิดรับชำระเงินประกัน',
          ),
        if (reservationCents(item['contractCents']) > 0)
          reservationText(
            c,
            '承包金支付尚未开通。|Contract payments are not yet available.|承包金支付尚未開通。|ยังไม่เปิดรับชำระเงินตามสัญญา',
          ),
      ],
    ];
    return reasons.isEmpty
        ? reservationText(
            c,
            '当前暂不能签约，请向门店负责人确认领取条件。|Signing is unavailable. Check eligibility with the store owner.|目前暫不能簽約，請向門店負責人確認領取條件。|ขณะนี้ยังลงนามไม่ได้ โปรดตรวจสอบเงื่อนไขกับเจ้าของร้าน',
          )
        : reasons.join('\n');
  }

  @override
  Widget build(BuildContext c) {
    final item = _item;
    final progress = item?['progress'] as Map?;
    final bookings = progress?['bookings'];
    final revenue = progress?['revenueCents'];
    return reservationScaffold(
      c,
      title: reservationText(c, '卡座签约合同|Table contract|卡座簽約合同|สัญญาโต๊ะ'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            TextButton(
              onPressed: _busy ? null : _load,
              child: Text(reservationText(c, '重新读取|Reload|重新讀取|โหลดใหม่')),
            ),
          ],
          if (item != null) ...[
            reservationPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['title'],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('${item['storeName']} · ${item['tableName']}'),
                  const SizedBox(height: 12),
                  Text(
                    contractStatus(c, item),
                    style: const TextStyle(color: reservationGold),
                  ),
                  if (item['status'] == 'published' &&
                      !reservationFlag(item['canClaim']))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        _signingNotice(c, item),
                        style: const TextStyle(
                          color: reservationGold,
                          height: 1.5,
                        ),
                      ),
                    ),
                  reservationRow(
                    reservationText(
                      c,
                      '整月独占|Exclusive whole month|整月獨占|ผูกขาดทั้งเดือน',
                    ),
                    item['month'],
                  ),
                  reservationRow(
                    reservationText(c, '门店时区|Store timezone|門店時區|เขตเวลาร้าน'),
                    item['timeZone'],
                  ),
                  reservationRow(
                    reservationText(c, '保证金|Guarantee|保證金|เงินประกัน'),
                    'CNY ${reservationMoney(item['guaranteeCents'])}',
                  ),
                  reservationRow(
                    reservationText(c, '承包资金|Contract funds|承包資金|เงินสัญญา'),
                    'CNY ${reservationMoney(item['contractCents'])}',
                  ),
                  reservationRow(
                    reservationText(c, '收取方|Collector|收取方|ผู้รับเงิน'),
                    reservationText(
                      c,
                      item['collector'] == 'store'
                          ? '商家|Merchant|商家|ร้านค้า'
                          : '平台|Platform|平台|แพลตฟอร์ม',
                    ),
                  ),
                  reservationRow(
                    reservationText(c, '带局比例|Hosting rate|帶局比例|อัตราเจ้าภาพ'),
                    item['effectiveOrganizerBps'] != null
                        ? '${(item['effectiveOrganizerBps'] as num) / 100}%'
                        : item['organizerBps'] != null
                        ? '${(item['organizerBps'] as num) / 100}%'
                        : reservationText(
                            c,
                            item['status'] == 'published' &&
                                    (item['commissionConfigured'] == false ||
                                        item['commissionConfigured'] == 0)
                                ? '待门店设置|Awaiting store setup|待門店設定|รอร้านค้าตั้งค่า'
                                : '按签约时等级|Level at signing|按簽約時等級|ระดับเมื่อลงนาม',
                          ),
                  ),
                ],
              ),
            ),
            reservationPanel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reservationText(
                      c,
                      '履约目标与规则|Targets and rules|履約目標與規則|เป้าหมายและกฎ',
                    ),
                    style: const TextStyle(fontSize: 20),
                  ),
                  const SizedBox(height: 16),
                  if (item['goalBookings'] > 0)
                    reservationRow(
                      reservationText(
                        c,
                        '有效订台次数目标|Valid table bookings target|有效訂台次數目標|เป้าหมายจำนวนจองที่สำเร็จ',
                      ),
                      bookings == null
                          ? '${item['goalBookings']}'
                          : '$bookings / ${item['goalBookings']}',
                    ),
                  if (reservationCents(item['goalRevenueCents']) > 0)
                    reservationRow(
                      reservationText(
                        c,
                        '营业收入目标|Revenue target|營業收入目標|เป้ารายได้',
                      ),
                      revenue == null
                          ? 'CNY ${reservationMoney(item['goalRevenueCents'])}'
                          : 'CNY ${reservationMoney(revenue)} / ${reservationMoney(item['goalRevenueCents'])}',
                    ),
                  Text(
                    reservationText(
                      c,
                      item['goalMode'] == 'all'
                          ? '所有启用目标均需达成|All enabled targets required|所有啟用目標均需達成|ต้องครบทุกเป้าหมาย'
                          : '任一启用目标达成|Any enabled target required|任一啟用目標達成|ต้องครบเป้าหมายใดก็ได้',
                    ),
                    style: const TextStyle(color: Colors.white60),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    item['description'],
                    style: const TextStyle(height: 1.6),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    reservationText(
                      c,
                      '保证金和承包资金分别记账，两项都按合同条件退回；不以月末到期自动视为完成。整月内只有签约合作者可发布该编号位置，商家预订和排位也检查独占条件。|Both funds are recorded separately and returned according to contract conditions, not automatically at month end. Only the signed partner publishes this position; reservations and assignments check exclusive rights.|保證金和承包資金分別記帳，兩項都按合同條件退回；不以月末到期自動視為完成。整月內只有簽約合作者可發布該編號位置，商家預訂和排位也檢查獨占條件。|เงินทั้งสองบันทึกแยกกันและคืนตามเงื่อนไข ไม่สำเร็จอัตโนมัติเมื่อสิ้นเดือน เฉพาะผู้ลงนามเผยแพร่โต๊ะนี้ การจองตรวจสิทธิ์ผูกขาดด้วย',
                    ),
                    style: const TextStyle(color: Colors.white60, height: 1.6),
                  ),
                ],
              ),
            ),
            for (final fund in reservationRows(item['funds']))
              _fundPanel(c, fund),
            if (item['status'] == 'funding')
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  reservationText(
                    c,
                    '两项资金全部确认到账后，开放本卡座发布权。|Publication opens after both required funds are received.|兩項資金全部確認到帳後，開放本卡座發布權。|เปิดสิทธิ์เผยแพร่เมื่อรับเงินที่ต้องชำระครบ',
                  ),
                  style: const TextStyle(color: Colors.white60, height: 1.5),
                ),
              ),
            if (reservationFlag(item['canComplete']))
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: reservationButton(
                  reservationText(
                    c,
                    '核对目标完成|Verify target completion|核對目標完成|ตรวจเป้าหมายสำเร็จ',
                  ),
                  _busy
                      ? null
                      : () => _fundAction({
                          'action': 'complete',
                          'contractRef': widget.contractRef,
                        }),
                  outline: true,
                ),
              ),
            if (item['completedAt'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Text(
                  '${reservationText(c, '已核对履约完成|Performance verified|已核對履約完成|ตรวจผลสำเร็จแล้ว')} · ${reservationDate(item['completedAt'])}',
                  style: const TextStyle(color: reservationGold),
                ),
              ),
            if (reservationFlag(item['canClaim']))
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _accepted,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _accepted = v == true),
                title: Text(
                  reservationText(
                    c,
                    '已阅读并同意本合同完整条款|I accept all contract terms|已閱讀並同意本合同完整條款|ยอมรับเงื่อนไขสัญญาทั้งหมด',
                  ),
                ),
              ),
          ],
        ],
      ),
      bottom: item != null && reservationFlag(item['canClaim'])
          ? reservationButton(
              reservationText(c, '领取并签约|Claim and sign|領取並簽約|รับงานและลงนาม'),
              !_busy && _accepted ? _claim : null,
            )
          : item != null &&
                item['status'] == 'active' &&
                reservationFlag(item['isMine'])
          ? reservationButton(
              reservationText(
                c,
                '发布本卡座AA邀请|Publish invitation for this table|發布本卡座AA邀請|เผยแพร่คำเชิญสำหรับโต๊ะนี้',
              ),
              _busy
                  ? null
                  : () => Navigator.of(c).push<String>(
                      MaterialPageRoute(
                        builder: (_) => PartyPublisherPage(
                          storeRef: item['storeRef'],
                          contractRef: widget.contractRef,
                        ),
                      ),
                    ),
            )
          : null,
    );
  }
}
