import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_member_records.dart';
import '../../../core/formatters/money.dart';
import '../../../core/session/secure_session_store.dart';
import '../data/together_hosted.dart';
import 'reservation_components.dart'
    show personalCancellationNotice, reservationDate, reservationText;

class TogetherHostedPage extends StatefulWidget {
  const TogetherHostedPage({
    super.key,
    required this.repository,
    this.partyRef,
    this.onUpdated,
  });

  final TogetherHostedRepository repository;
  final String? partyRef;
  final ValueChanged<HostedParty>? onUpdated;

  static String title(BuildContext context) =>
      reservationText(context, '我发起的活动|Events I host|我發起的活動|กิจกรรมที่ฉันจัด');

  @override
  State<TogetherHostedPage> createState() => _TogetherHostedPageState();
}

class _TogetherHostedPageState extends State<TogetherHostedPage> {
  final _parties = <HostedParty>[];
  final _entries = <DepositEntry>[];
  late final StreamSubscription<void> _sessionChanges;
  String? _next, _failedAfter;
  bool _loading = false, _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _sessionChanges = SecureSessionStore.changes.stream.listen((_) {
      _parties.clear();
      _entries.clear();
      _next = null;
      _loading = false;
      _load();
    });
    _load();
  }

  @override
  void dispose() {
    _sessionChanges.cancel();
    super.dispose();
  }

  Future<void> _load([String? after]) async {
    if (_loading) return;
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      if (widget.partyRef case final ref?) {
        final result = await widget.repository.depositHistory(
          ref,
          after: after,
        );
        if (!mounted || generation != _generation) return;
        _parties
          ..clear()
          ..add(result.party);
        if (after == null) _entries.clear();
        _entries.addAll(result.entries);
        _next = result.next;
        widget.onUpdated?.call(result.party);
      } else {
        final result = await widget.repository.hosted(after: after);
        if (!mounted || generation != _generation) return;
        if (after == null) _parties.clear();
        _parties.addAll(result.items);
        _next = result.next;
      }
    } catch (_) {
      if (!mounted || generation != _generation) return;
      _failed = true;
      _failedAfter = after;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  void _openDeposit(HostedParty party) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TogetherHostedPage(
          repository: widget.repository,
          partyRef: party.ref,
          onUpdated: (updated) {
            final i = _parties.indexWhere((p) => p.ref == updated.ref);
            if (mounted && i >= 0) setState(() => _parties[i] = updated);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String text(String s) => reservationText(context, s);
    final history = widget.partyRef != null;
    return Scaffold(
      backgroundColor: memberRecordsBackground,
      appBar: kingAppBar(
        context: context,
        title: Text(
          history
              ? text('押金明细|Deposit history|押金明細|รายการเงินมัดจำ')
              : TogetherHostedPage.title(context),
        ),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator.noSpinner(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              for (final party in _parties)
                _HostedCard(
                  party: party,
                  onTap: history || party.deposit == null
                      ? null
                      : () => _openDeposit(party),
                ),
              if (history && _parties.isNotEmpty) ...[
                Text(
                  text(
                    '参加者付款并入场核销后，按商家实收金额（含适用补贴）解冻，最多解冻剩余押金。|The deposit is released only after payment and check-in. Each release is limited to the venue’s receipts, including applicable subsidies, and the amount still held.|參加者付款並入場核銷後，按商家實收金額（含適用補貼）解凍，最多解凍剩餘押金。|เงินมัดจำจะคืนเมื่อชำระเงินและเช็กอินแล้ว ตามยอดรับจริงของร้านรวมเงินอุดหนุนที่เกี่ยวข้อง แต่ไม่เกินเงินมัดจำที่เหลือ',
                  ),
                  style: memberRecordMetadata.copyWith(height: 1.6),
                ),
                const SizedBox(height: 16),
                for (final entry in _entries) _DepositRow(entry),
              ],
              if (!_loading)
                if (_failed)
                  TextButton(
                    onPressed: () => _load(_failedAfter),
                    child: Text(
                      text(
                        '加载失败，点击重试|Couldn’t load. Try again|載入失敗，點擊重試|โหลดไม่สำเร็จ แตะเพื่อลองอีกครั้ง',
                      ),
                    ),
                  )
                else if (_next != null)
                  TextButton(
                    onPressed: () => _load(_next),
                    child: Text(text('加载更多|Load more|載入更多|โหลดเพิ่มเติม')),
                  )
                else if (history ? _entries.isEmpty : _parties.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 44),
                    child: Text(
                      text(
                        history
                            ? '暂无押金明细|No deposit entries yet|暫無押金明細|ยังไม่มีรายการเงินมัดจำ'
                            : '你还没有发起活动|You haven’t hosted any events yet|你還沒有發起活動|คุณยังไม่ได้จัดกิจกรรม',
                      ),
                      textAlign: TextAlign.center,
                      style: memberRecordMetadata,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HostedCard extends StatelessWidget {
  const _HostedCard({required this.party, required this.onTap});

  final HostedParty party;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    String text(String s) => reservationText(context, s);
    final publisher = text(switch (party.publisherType) {
      'official' => '门店官方|Venue|門店官方|ร้านค้า',
      'collaborator' => '签约合作者|Partner|簽約合作者|พาร์ตเนอร์',
      _ => '个人发起|Personal|個人發起|ส่วนบุคคล',
    });
    final status = text(switch (party.status) {
      'ended' => '已结束|Ended|已結束|จบแล้ว',
      'cancelled' => '已取消|Cancelled|已取消|ยกเลิกแล้ว',
      'scheduled' => '已排期|Scheduled|已排期|กำหนดวันแล้ว',
      _ => '已发布|Published|已發布|เผยแพร่แล้ว',
    });
    final start = reservationDate(party.startsAt);
    final end = reservationDate(party.endsAt);
    final sameDay = DateUtils.isSameDay(party.startsAt, party.endsAt);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MemberRecordPanel(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MemberRecordHeading(
              title: party.theme,
              status: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MemberRecordStatus(
                    status,
                    muted:
                        party.status == 'ended' || party.status == 'cancelled',
                  ),
                  Text(publisher, style: memberRecordMetadata),
                ],
              ),
              venue: MemberRecordVenue(party.storeName),
            ),
            const SizedBox(height: 6),
            Text(
              '$start – ${sameDay ? end.substring(11) : end}',
              style: memberRecordMetadata,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 18,
              runSpacing: 4,
              children: [
                Text('${text('报名|Booked|報名|จอง')} ${party.paidCount}'),
                Text(
                  '${text('核销|Checked in|核銷|เช็กอิน')} ${party.admittedCount}',
                ),
                Text('${text('容量|Capacity|容量|ที่นั่ง')} ${party.capacity}'),
              ],
            ),
            if (party.publisherType == 'personal' &&
                (party.status == 'published' ||
                    party.status == 'scheduled')) ...[
              const SizedBox(height: 10),
              Text(
                personalCancellationNotice(context),
                style: memberRecordMetadata,
              ),
            ],
            if (party.organizerEarnings case final earnings?) ...[
              const Divider(color: memberRecordsLine, height: 24),
              MemberRecordField(
                text(
                  '合同带局费率|Contract host rate|合約帶局費率|อัตราค่าจัดกิจกรรมตามสัญญา',
                ),
                '${moneyUnits(earnings.rateBps, precision: 2)}%',
              ),
              MemberRecordField(
                text('有效计佣额|Eligible spend|有效計佣額|ยอดที่นำมาคิดค่าคอมมิชชัน'),
                '¥${moneyCents(earnings.eligibleCents)}',
              ),
              MemberRecordField(
                text('本人待生效|My pending earnings|本人待生效|รายได้ของฉันที่รอมีผล'),
                '¥${moneyCents(earnings.pendingCents)}',
              ),
              MemberRecordField(
                text('本人已生效|My matured earnings|本人已生效|รายได้ของฉันที่มีผลแล้ว'),
                '¥${moneyCents(earnings.maturedCents)}',
              ),
              if (earnings.reversedCents > 0)
                MemberRecordField(
                  text('已冲正|Reversed|已沖正|ยอดที่ถูกกลับรายการ'),
                  '¥${moneyCents(earnings.reversedCents)}',
                ),
              if (earnings.nextAvailableAt case final next?)
                MemberRecordField(
                  text('下笔生效时间|Next maturity|下筆生效時間|มีผลครั้งถัดไป'),
                  '${reservationDate(next)} ${text('北京时间|Beijing time|北京時間|เวลาปักกิ่ง')}',
                ),
              const SizedBox(height: 6),
              Text(
                text(
                  '有效计佣额已剔除冲正。关联推荐提成已从带局份额中扣除。已生效金额不等于可提现余额。|Eligible spend excludes reversals. Referral commissions are deducted from the host share. Matured earnings may differ from your withdrawable balance.|有效計佣額已扣除沖正。關聯推薦提成已從帶局份額中扣除。已生效金額不等於可提現餘額。|ยอดคิดค่าคอมมิชชันไม่รวมรายการที่ถูกกลับ ค่าคอมมิชชันแนะนำถูกหักจากส่วนแบ่งผู้จัดแล้ว รายได้ที่มีผลแล้วอาจต่างจากยอดที่ถอนได้',
                ),
                style: memberRecordMetadata.copyWith(height: 1.5),
              ),
            ],
            if (party.deposit case final deposit?) ...[
              const Divider(color: memberRecordsLine, height: 24),
              MemberRecordField(
                text('初始押金|Initial deposit|初始押金|มัดจำเริ่มต้น'),
                '¥${moneyCents(deposit.totalCents)}',
              ),
              MemberRecordField(
                text('已解冻|Released|已解凍|คืนแล้ว'),
                '¥${moneyCents(deposit.releasedCents)}',
              ),
              MemberRecordField(
                text('仍冻结|Still held|仍凍結|ยังกันไว้'),
                '¥${moneyCents(deposit.remainingCents)}',
              ),
              if (party.status == 'ended' && deposit.remainingCents > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    text(
                      '剩余押金继续冻结，待确认结算。|The remaining deposit stays on hold pending settlement confirmation.|剩餘押金繼續凍結，待確認結算。|เงินมัดจำคงเหลือยังถูกกันไว้จนกว่าจะยืนยันการชำระบัญชี',
                    ),
                    style: const TextStyle(
                      color: memberRecordsAccent,
                      height: 1.5,
                    ),
                  ),
                ),
              if (onTap != null)
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        text('押金明细|Deposit history|押金明細|รายการเงินมัดจำ'),
                        style: const TextStyle(color: memberRecordsAccent),
                      ),
                    ),
                    memberRecordChevron,
                  ],
                ),
            ] else if (party.publisherType == 'personal') ...[
              const SizedBox(height: 10),
              Text(
                text(
                  '无押金冻结记录|No deposit hold on record|無押金凍結記錄|ไม่มีประวัติการกันเงินมัดจำ',
                ),
                style: memberRecordMetadata,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DepositRow extends StatelessWidget {
  const _DepositRow(this.entry);
  final DepositEntry entry;

  @override
  Widget build(BuildContext context) {
    String text(String s) => reservationText(context, s);
    final freeze = entry.kind == 'freeze';
    final amount = '¥${moneyCents(entry.amountCents)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MemberRecordPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(reservationDate(entry.createdAt), style: memberRecordMetadata),
            const SizedBox(height: 4),
            if (!freeze)
              MemberRecordField(
                text('商家实收|Venue receipts|商家實收|ร้านได้รับจริง'),
                '¥${moneyCents(entry.paidCents)}',
              ),
            MemberRecordField(
              text(
                freeze
                    ? '发布冻结|Held at publication|發布凍結|กันเงินเมื่อเผยแพร่'
                    : '本次核销解冻|Released at check-in|本次核銷解凍|คืนเมื่อเช็กอิน',
              ),
              amount,
            ),
          ],
        ),
      ),
    );
  }
}
