import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_language.dart';
import '../../../core/session/secure_session_store.dart';
import '../data/partner_repository.dart';
import 'partner_strings.dart';

class PartnerHostingPage extends StatefulWidget {
  const PartnerHostingPage({super.key, required this.call, this.storeRef})
    : _register = false;

  const PartnerHostingPage._offer({required this.call, required this.storeRef})
    : _register = true;

  final PartnerCall call;
  final String? storeRef;
  final bool _register;

  @override
  State<PartnerHostingPage> createState() => _PartnerHostingState();
}

class _PartnerHostingState extends State<PartnerHostingPage> {
  final _items = <Map<String, dynamic>>[];
  late final StreamSubscription<void> _session;
  int _page = 0;
  bool _busy = false, _failed = false, _more = false, _invalid = false;
  Map<String, dynamic>? _party, _candidate;
  String _memberId = '', _terms = '';
  String? _offerRef;
  bool _invalidPartner = false, _retryNext = false;

  String t(String values) =>
      kingText(Localizations.localeOf(context), values.split('|'));
  String text(String key) => partnerText(context, key);
  String get _registerTitle => t('登记带局|New hosting offer|登記帶局|ลงทะเบียนงาน');
  String get _termsTitle =>
      t('报价及协商条款|Offer and agreed terms|報價及協商條款|ค่าตอบแทนและเงื่อนไขที่ตกลง');
  String get _notice => t(
    '仅供双方核对约定，尚未入账。|For both parties to review. No earnings have been credited.|僅供雙方核對約定，尚未入帳。|สำหรับทั้งสองฝ่ายตรวจสอบข้อตกลง ยังไม่ได้บันทึกรายได้',
  );

  @override
  void initState() {
    super.initState();
    _session = SecureSessionStore.changes.stream.listen((_) {
      setState(() {
        _invalid = true;
        _items.clear();
        _candidate = _party = null;
      });
    });
    _load();
  }

  @override
  void dispose() {
    _session.cancel();
    super.dispose();
  }

  Future<void> _load({bool next = false}) async {
    if (_busy || _invalid) return;
    final page = next ? _page + 1 : 0;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final result = await widget.call({
        'action': widget._register ? 'hosting_parties' : 'hosting_list',
        'storeRef': ?widget.storeRef,
        'page': page,
      });
      if (!mounted || _invalid) return;
      final rows = (result['items'] as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!next) _items.clear();
      _items.addAll(rows);
      _page = page;
      _more = result['hasMore'] == true || result['hasMore'] == 1;
    } catch (_) {
      _failed = true;
      _retryNext = next;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PartnerHostingPage._offer(
          call: widget.call,
          storeRef: widget.storeRef!,
        ),
      ),
    );
    if (mounted && saved == true) await _load();
  }

  Future<void> _verify() async {
    if (!RegExp(r'^KM[0-9A-Z]{1,62}$').hasMatch(_memberId)) {
      setState(() => _invalidPartner = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _invalidPartner = false;
      _candidate = null;
    });
    try {
      final result = await widget.call({
        'action': 'referrer',
        'memberId': _memberId,
      });
      if (!mounted || _invalid) return;
      final person = Map<String, dynamic>.from(result['referrer'] as Map);
      if (person['memberId'] != _memberId) throw const FormatException();
      _candidate = person;
    } catch (_) {
      _invalidPartner = true;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _write(Map<String, dynamic> action) async {
    if (_busy || _invalid) return;
    setState(() => _busy = true);
    try {
      await widget.call(action);
    } catch (_) {
      if (mounted && !_invalid) {
        setState(() => _busy = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(text('taskError'))));
      }
      return;
    }
    if (!mounted || _invalid) return;
    if (widget._register) {
      Navigator.pop(context, true);
    } else {
      _busy = false;
      await _load();
    }
  }

  String _time(String value) =>
      DateTime.parse(value)
          .toUtc()
          .add(const Duration(hours: 8))
          .toString()
          .substring(0, 16);

  String _when(Map<String, dynamic> item) {
    final start = _time(item['startsAt'] as String);
    final end = _time(item['endsAt'] as String);
    final until = start.substring(0, 10) == end.substring(0, 10)
        ? end.substring(11)
        : end;
    return '$start – $until';
  }

  String _host(Map<String, dynamic> item) {
    final name = item['name'] as String?;
    final id = item['memberId'] as String;
    return name == null || name.isEmpty || name == id ? id : '$name · $id';
  }

  Widget _card(List<Widget> children) => Card(
    margin: const EdgeInsets.only(top: 14),
    color: const Color(0xff202020),
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: children,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final creating = widget._register;
    return Scaffold(
      backgroundColor: const Color(0xff111111),
      appBar: kingAppBar(
        context: context,
        title: Text(creating ? _registerTitle : text('hosting')),
        centerTitle: true,
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xff111111),
        actions: [
          if (!creating && !_invalid)
            IconButton(
              onPressed: _busy ? null : () => _load(),
              tooltip: text('refresh'),
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _invalid
            ? Center(child: Text(text('sessionChanged')))
            : ListView(
                padding: const EdgeInsets.all(16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  Text(
                    _notice,
                    style: const TextStyle(color: Colors.white70, height: 1.45),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      '时间均为北京时间|All times are Beijing time|時間均為北京時間|เวลาทั้งหมดเป็นเวลาปักกิ่ง',
                    ),
                    style: const TextStyle(fontSize: 12, color: Colors.white60),
                  ),
                  if (!creating && widget.storeRef != null) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _busy || _failed ? null : _create,
                      icon: const Icon(Icons.add),
                      label: Text(_registerTitle),
                    ),
                  ],
                  if (creating && _party != null)
                    _form(_party!)
                  else ...[
                    if (creating && _items.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Text(
                          t(
                            '选择本店活动|Select an event|選擇本店活動|เลือกกิจกรรมของร้าน',
                          ),
                        ),
                      ),
                    for (final item in _items)
                      if (creating) _choice(item) else _record(item),
                    if (_failed)
                      TextButton(
                        onPressed: () => _load(next: _retryNext),
                        child: Text(text('failed')),
                      )
                    else if (_more)
                      TextButton(
                        onPressed: _busy ? null : () => _load(next: true),
                        child: Text(text('more')),
                      )
                    else if (!_busy && _items.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Text(
                          creating
                              ? t(
                                  '暂无可选的官方场次|No official events available|暫無可選的官方場次|ยังไม่มีกิจกรรมของร้านให้เลือก',
                                )
                              : text('empty'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _choice(Map<String, dynamic> item) => _card([
    ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(item['theme'] as String),
      subtitle: Text(_when(item)),
      trailing: const Icon(Icons.chevron_right),
      onTap: _busy
          ? null
          : () => setState(() {
              _party = item;
              _offerRef = null;
            }),
    ),
  ]);

  Widget _form(Map<String, dynamic> party) {
    final ready = !_busy && _candidate != null && _terms.trim().isNotEmpty;
    return _card([
      Text(
        party['theme'] as String,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      Text(_when(party), style: const TextStyle(color: Colors.white70)),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: _busy ? null : () => setState(() => _party = null),
          child: Text(t('更换场次|Change event|更換場次|เปลี่ยนกิจกรรม')),
        ),
      ),
      TextFormField(
        initialValue: _memberId,
        textCapitalization: TextCapitalization.characters,
        enabled: !_busy,
        onChanged: (value) => setState(() {
          _memberId = value.trim().toUpperCase();
          _candidate = null;
          _invalidPartner = false;
          _offerRef = null;
        }),
        onFieldSubmitted: (_) => _verify(),
        decoration: InputDecoration(
          labelText: text('memberId'),
          suffixIcon: TextButton(
            onPressed: _busy ? null : _verify,
            child: Text(t('核对|Verify|核對|ตรวจสอบ')),
          ),
        ),
      ),
      if (_invalidPartner)
        Text(
          t(
            '未能核对带局人，请确认会员号及合作资格后重试。|Could not verify the host. Check the member ID and partner status, then retry.|未能核對帶局人，請確認會員號及合作資格後重試。|ตรวจสอบผู้จัดไม่ได้ กรุณาตรวจเลขสมาชิกและสถานะพาร์ทเนอร์แล้วลองอีกครั้ง',
          ),
          style: const TextStyle(color: Colors.orangeAccent),
        ),
      if (_candidate case final person?)
        Text(
          _host(person),
          style: const TextStyle(
            color: Color(0xffcebea4),
            fontWeight: FontWeight.w600,
          ),
        ),
      const SizedBox(height: 6),
      Text(_termsTitle),
      TextFormField(
        initialValue: _terms,
        enabled: !_busy,
        minLines: 3,
        maxLines: 8,
        maxLength: 500,
        decoration: InputDecoration(
          hintText: t(
            '填写双方谈妥的报价和约定|Enter the agreed price and terms|填寫雙方談妥的報價和約定|ระบุค่าตอบแทนและเงื่อนไขที่ตกลงกัน',
          ),
          hintMaxLines: 3,
        ),
        onChanged: (value) => setState(() {
          _terms = value;
          _offerRef = null;
        }),
      ),
      FilledButton(
        onPressed: ready
            ? () => _confirm('hosting_offer', party, _candidate!, _terms.trim())
            : null,
        child: Text(_label('hosting_offer')),
      ),
    ]);
  }

  String _label(String action) => switch (action) {
    'hosting_offer' => t('发送约定|Send offer|傳送約定|ส่งข้อตกลง'),
    'hosting_withdraw' => t('撤回|Withdraw offer|撤回|ถอนข้อเสนอ'),
    'hosting_claim' => t('确认领取|Accept offer|確認領取|ยืนยันรับงาน'),
    'hosting_decline' => text('reject'),
    _ => throw ArgumentError(action),
  };

  Future<void> _confirm(
    String action,
    Map<String, dynamic> item,
    Map<String, dynamic> host,
    String terms,
  ) async {
    FocusScope.of(context).unfocus();
    final sending = action == 'hosting_offer';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(_label(action)),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            if (sending)
              Text(
                t(
                  '请核对场次、带局人和报价。|Review the event, host and price.|請核對場次、帶局人和報價。|กรุณาตรวจสอบกิจกรรม ผู้จัด และค่าตอบแทน',
                ),
              ),
            Text(
              item['theme'] as String,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(_when(item)),
            Text(_host(host)),
            Text(terms),
            Text(_notice, style: const TextStyle(color: Color(0xffcebea4))),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(text('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(text('confirm')),
          ),
        ],
      ),
    );
    if (!mounted || _invalid || confirmed != true) return;
    await _write({
      'action': action,
      'storeRef': ?widget.storeRef,
      if (sending) ...{
        'requestId': _offerRef ??= const Uuid().v4(),
        'partyRef': item['partyRef'],
        'memberId': host['memberId'],
        'description': terms,
      } else
        'taskRef': item['taskRef'],
    });
  }

  Widget _record(Map<String, dynamic> item) {
    final upcoming =
        item['phase'] == 'upcoming' && item['partyStatus'] == 'published';
    final actionable = item['status'] == 'offered' && upcoming;
    final state = switch (item['status']) {
      'claimed' => t('已领取|Accepted|已領取|รับงานแล้ว'),
      'withdrawn' => t('已撤回|Withdrawn|已撤回|ถอนแล้ว'),
      'declined' => t('已拒绝|Declined|已拒絕|ปฏิเสธแล้ว'),
      _ =>
        upcoming
            ? t('待领取|Awaiting acceptance|待領取|รอรับงาน')
            : t('未领取|Not accepted|未領取|ยังไม่ได้รับงาน'),
    };
    final phase = switch (item['phase']) {
      'upcoming' => t('未开场|Upcoming|未開場|ยังไม่เริ่ม'),
      'running' => t('活动中|Live|活動中|กำลังจัดกิจกรรม'),
      'ended' => t('已结束|Ended|已結束|สิ้นสุดแล้ว'),
      _ => t('已取消|Cancelled|已取消|ยกเลิกแล้ว'),
    };
    final refund = switch (item['refunds']) {
      'processing' => t(
        '收退款核对中|Payment or refund pending|收退款核對中|กำลังตรวจสอบการชำระหรือคืนเงิน',
      ),
      'review' => t('退款待复核|Refunds under review|退款待覆核|รอตรวจสอบการคืนเงิน'),
      _ => t('无待处理退款|No outstanding refunds|無待處理退款|ไม่มีการคืนเงินค้างอยู่'),
    };
    final terms = item['description'] as String;
    Widget action(String key, {bool primary = false}) {
      final onTap = _busy || _failed
          ? null
          : () => _confirm(key, item, item, terms);
      return primary
          ? FilledButton(onPressed: onTap, child: Text(_label(key)))
          : TextButton(onPressed: onTap, child: Text(_label(key)));
    }

    return _card([
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        runSpacing: 4,
        children: [
          Text(
            state,
            style: const TextStyle(
              color: Color(0xffcebea4),
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(phase, style: const TextStyle(color: Colors.white70)),
        ],
      ),
      Text(
        item['theme'] as String,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      Text(item['storeName'] as String),
      Text(_when(item), style: const TextStyle(color: Colors.white70)),
      const Divider(color: Colors.white12),
      Text(_host(item)),
      Text(
        _termsTitle,
        style: const TextStyle(fontSize: 13, color: Colors.white60),
      ),
      Text(terms, style: const TextStyle(height: 1.45)),
      if (item['claimedAt'] case final String time)
        Text(
          '$state · ${_time(time)}',
          style: const TextStyle(fontSize: 13, color: Colors.white70),
        ),
      if (item['status'] == 'claimed')
        Text(
          refund,
          style: TextStyle(
            fontSize: 13,
            color: item['refunds'] == 'clear'
                ? Colors.white60
                : Colors.orangeAccent,
          ),
        ),
      if (actionable)
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            if (widget.storeRef != null)
              action('hosting_withdraw')
            else ...[
              action('hosting_decline'),
              action('hosting_claim', primary: true),
            ],
          ],
        ),
    ]);
  }
}
