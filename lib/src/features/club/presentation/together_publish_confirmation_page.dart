import 'merchant_poster_panel.dart';

import 'package:kingclub/src/core/formatters/money.dart';

import '../data/together_rule_summary.dart';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../auth/domain/auth_repository.dart';
import '../../../core/media/cached_media_image.dart';
import '../data/secure_together_publication.dart';
import '../data/together_party_draft.dart';
import 'friday_schedule_page.dart';
import 'legacy_club_components.dart';
import 'reservation_components.dart';
import 'together_activity_page.dart' show openInvitedTogetherActivity;

/// Returns the server's party reference only after confirmed publication.
class TogetherPublishConfirmationPage extends StatefulWidget {
  const TogetherPublishConfirmationPage({
    super.key,
    required this.draft,
    required this.publication,
  });
  final TogetherPartyDraft draft;
  final SecureTogetherPublication publication;
  @override
  State<TogetherPublishConfirmationPage> createState() => _ConfirmationState();
}

class _ConfirmationState extends State<TogetherPublishConfirmationPage> {
  final _quoteRequest = const Uuid().v4();
  final _publishRequest = const Uuid().v4();
  TogetherPublicationQuote? _quote;
  bool _busy = true, _accepted = false, _attempted = false;
  String? _error;
  String? _publishedRef;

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
      final quote = await widget.publication.quote(
        widget.draft,
        requestRef: _quoteRequest,
      );
      if (mounted) setState(() => _quote = quote);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法取得报价，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publish() async {
    final quote = _quote;
    if (_busy || !_accepted || quote == null) return;
    // A previous result may be unknown: do not replace either request or quote.
    if (!_attempted && !quote.expiresAt.isAfter(DateTime.now())) {
      setState(() => _error = '报价已过期，请返回重新确认');
      return;
    }
    if (!_attempted && !widget.draft.startsAt.isAfter(DateTime.now())) {
      setState(() => _error = '活动开始时间已过，请返回重新选择时间');
      return;
    }
    setState(() {
      _busy = true;
      _attempted = true;
      _error = null;
    });
    try {
      final ref = await widget.publication.publish(
        quote,
        requestRef: _publishRequest,
      );
      if (!mounted) return;
      setState(() => _publishedRef = ref);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = '发布结果尚未确认，请点击重试确认，避免重新发起');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _money(String cents) {
    final n = BigInt.parse(cents);
    return moneyCents(n);
  }

  Widget _seatTiming(TogetherPartyDraft draft) {
    final hours = draft.autoSeatHours;
    if (hours == null) {
      return reservationRow(
        reservationText(context, '分桌方式|Seating|分桌方式|การจัดโต๊ะ'),
        reservationText(
          context,
          '报名时自选或随机分配|Choose a seat or assign randomly at signup|報名時自選或隨機分配|เลือกที่นั่งเองหรือสุ่มตอนสมัคร',
        ),
      );
    }
    final first = draft.startsAt.subtract(Duration(hours: hours));
    final last = first.add(Duration(days: draft.dailyCount - 1));
    final now = DateTime.now();
    String seatTime(DateTime time) => time.isAfter(now)
        ? TogetherPartySchedule.beijingTime(time)
        : reservationText(
            context,
            '报名后立即补位|Seat immediately at signup|報名後立即補位|จัดที่นั่งทันทีเมื่อสมัคร',
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        reservationRow(
          reservationText(context, '自动分桌|Auto seating|自動分桌|จัดโต๊ะอัตโนมัติ'),
          reservationText(
            context,
            '每场开场前 $hours 小时|$hours h before each session|每場開場前 $hours 小時|ก่อนเริ่มแต่ละรอบ $hours ชม.',
          ),
        ),
        reservationRow(
          draft.dailyCount > 1
              ? reservationText(
                  context,
                  '首场分桌（北京时间）|First seating (Beijing time)|首場分桌（北京時間）|จัดโต๊ะรอบแรก (เวลาปักกิ่ง)',
                )
              : reservationText(
                  context,
                  '分桌时间（北京时间）|Seating (Beijing time)|分桌時間（北京時間）|เวลาจัดโต๊ะ (เวลาปักกิ่ง)',
                ),
          seatTime(first),
        ),
        if (draft.dailyCount > 1)
          reservationRow(
            reservationText(
              context,
              '末场分桌（北京时间）|Last seating (Beijing time)|末場分桌（北京時間）|จัดโต๊ะรอบสุดท้าย (เวลาปักกิ่ง)',
            ),
            seatTime(last),
          ),
        Text(
          reservationText(
            context,
            '报名时不选座。分桌前入场券显示待分配，到点后报名立即补位。|Guests don’t choose seats. Tickets show seating pending until assignment. Later signups get a seat immediately.|報名時不選座。分桌前入場券顯示待分配，到點後報名立即補位。|ไม่เลือกที่นั่งตอนสมัคร บัตรจะแสดงว่ารอจัดโต๊ะ ผู้ที่สมัครหลังถึงเวลาจะได้ที่นั่งทันที',
          ),
          style: const TextStyle(color: Colors.white60, height: 1.5),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _quote;
    final draft = widget.draft;
    final ref = _publishedRef;
    final days = draft.dailyCount;
    final daily = days > 1;
    String displayTime(DateTime date) => draft.weeklyFriday || daily
        ? TogetherPartySchedule.beijingTime(date)
        : reservationDate(date);
    return PopScope<String>(
      canPop: !_busy && ref == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && ref != null) Navigator.of(context).pop(ref);
      },
      child: LegacyClubScaffold(
        title: ref == null ? '确认发布' : '发布成功',
        titleColor: Colors.white,
        titleFontSize: 17,
        titleFontWeight: FontWeight.w600,
        showMockLabel: false,
        onBack: () {
          if (!_busy) Navigator.of(context).pop(ref);
        },
        child: ListView(
          key: ValueKey(ref),
          padding: const EdgeInsets.all(20),
          children: [
            if (draft.official) ...[
              reservationPanel(
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: 72,
                        child: CachedMediaImage(
                          draft.background.url,
                          alignment: Alignment.topCenter,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            draft.theme,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            draft.store.name,
                            style: const TextStyle(color: legacyGold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (draft.posters.length > 1 ||
                  draft.poster.ref != draft.background.ref)
                reservationPanel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reservationText(context, '独立海报|Posters|獨立海報|โปสเตอร์'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 9,
                        children: [
                          for (final art in draft.posters)
                            InkWell(
                              onTap: () => previewMerchantPoster(context, art),
                              child: CachedMediaImage(
                                art.url,
                                width: 49,
                                height: 66,
                                fit: BoxFit.contain,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (draft.description.isNotEmpty)
                reservationPanel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        reservationText(
                          context,
                          '活动介绍|Description|活動介紹|รายละเอียด',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        draft.description,
                        style: const TextStyle(
                          color: Colors.white70,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
            ] else ...[
              Text(
                draft.theme,
                style: const TextStyle(
                  color: legacyGold,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(draft.store.name, style: const TextStyle(color: legacyGold)),
              const SizedBox(height: 16),
            ],
            reservationPanel(
              Column(
                children: [
                  if (draft.weeklyFriday)
                    reservationRow(
                      reservationText(
                        context,
                        '活动排期|Schedule|活動排期|ตารางกิจกรรม',
                      ),
                      reservationText(
                        context,
                        '每周五 · 北京时间|Every Friday · Beijing time|每週五 · 北京時間|ทุกวันศุกร์ · เวลาปักกิ่ง',
                      ),
                    ),
                  if (daily) ...[
                    reservationRow(
                      reservationText(context, '每日固定场|Daily|每日固定場|ทุกวัน'),
                      reservationText(
                        context,
                        '连续 $days 天 · 共 $days 场|$days days · $days sessions|連續 $days 天 · 共 $days 場|$days วัน · $days รอบ',
                      ),
                    ),
                    reservationRow(
                      reservationText(
                        context,
                        '首场（北京时间）|First session (Beijing time)|首場（北京時間）|รอบแรก (เวลาปักกิ่ง)',
                      ),
                      TogetherPartySchedule.beijingRange(
                        draft.startsAt,
                        draft.endsAt,
                      ),
                    ),
                    reservationRow(
                      reservationText(
                        context,
                        '末场（北京时间）|Last session (Beijing time)|末場（北京時間）|รอบสุดท้าย (เวลาปักกิ่ง)',
                      ),
                      TogetherPartySchedule.beijingRange(
                        draft.startsAt,
                        draft.endsAt,
                        dayOffset: days - 1,
                      ),
                    ),
                  ] else ...[
                    reservationRow('开始时间', displayTime(draft.startsAt)),
                    reservationRow('结束时间', displayTime(draft.endsAt)),
                  ],
                  reservationRow('地点', draft.place),
                  reservationRow(
                    draft.contractRef == null ? '预留位置' : '签约位置',
                    draft.reservedTables.map((t) => t.name).join('、'),
                  ),
                  if (draft.official && !draft.weeklyFriday) _seatTiming(draft),
                  reservationRow(
                    daily
                        ? reservationText(
                            context,
                            '每场人数|Guests per session|每場人數|จำนวนคนต่อรอบ',
                          )
                        : '活动人数',
                    draft.maleSeats == null
                        ? '${draft.capacity} 人'
                        : '${draft.capacity} 人（男 ${draft.maleSeats} · 女 ${draft.femaleSeats}）',
                  ),
                  if (draft.official && draft.package == null)
                    reservationRow(
                      reservationText(
                        context,
                        '每桌套餐|Package per table|每桌套餐|แพ็กเกจต่อโต๊ะ',
                      ),
                      reservationText(
                        context,
                        '无套餐|No package|無套餐|ไม่มีแพ็กเกจ',
                      ),
                    ),
                  if (draft.package case final package?)
                    reservationRow(
                      daily
                          ? reservationText(
                              context,
                              '每场套餐|Package per session|每場套餐|แพ็กเกจต่อรอบ',
                            )
                          : '活动套餐',
                      '${package.name} × ${draft.packageCount}',
                    ),
                  reservationRow(
                    daily
                        ? reservationText(
                            context,
                            '每场基础消费|Base cost per session|每場基礎消費|ค่าใช้จ่ายพื้นฐานต่อรอบ',
                          )
                        : '基准总价',
                    '¥${moneyCents(draft.totalCostMinor)}',
                  ),
                  if (ref == null && q != null)
                    reservationRow(
                      '报价有效至',
                      '${displayTime(q.expiresAt)}:${q.expiresAt.second.toString().padLeft(2, '0')}',
                    ),
                  if (ref != null && !draft.backedPublication && q != null)
                    reservationRow(
                      reservationText(
                        context,
                        '已冻结押金|Deposit held|已凍結押金|เงินมัดจำที่กันไว้',
                      ),
                      '¥${_money(q.depositCents)}',
                    ),
                ],
              ),
            ),
            if (ref != null) ...[
              const SizedBox(height: 20),
              Text(
                daily
                    ? reservationText(
                        context,
                        '首场活动编号|First session ID|首場活動編號|รหัสรอบแรก',
                      )
                    : '活动编号',
                style: const TextStyle(color: Colors.white60),
              ),
              const SizedBox(height: 6),
              SelectableText(ref, style: const TextStyle(color: legacyGold)),
              if (daily) ...[
                const SizedBox(height: 12),
                Text(
                  reservationText(
                    context,
                    '已发布 $days 场。打开首场详情，切换日期可查看其他场次。|$days sessions published. Open the first session and select another date to view it.|已發布 $days 場。打開首場詳情，切換日期可查看其他場次。|เผยแพร่แล้ว $days รอบ เปิดรายละเอียดรอบแรกแล้วเลือกวันที่อื่นเพื่อดูรอบนั้น',
                  ),
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
              if (!draft.backedPublication) ...[
                const SizedBox(height: 12),
                Text(
                  reservationText(
                    context,
                    '在「AA邀请」点击头像，进入「我发起的活动」查看押金明细。|In AA invitations, tap your avatar, then Events I host to see your deposit history.|在「AA邀請」點擊頭像，進入「我發起的活動」查看押金明細。|ในคำเชิญ AA แตะรูปโปรไฟล์ แล้วเลือกกิจกรรมที่ฉันจัดเพื่อดูรายการเงินมัดจำ',
                  ),
                  style: const TextStyle(color: Colors.white70, height: 1.5),
                ),
              ],
              const SizedBox(height: 24),
              reservationButton(
                daily
                    ? reservationText(
                        context,
                        '查看首场|View first session|查看首場|ดูรอบแรก',
                      )
                    : '查看活动',
                () => openInvitedTogetherActivity(context, ref),
              ),
              if (draft.weeklyFriday) ...[
                const SizedBox(height: 12),
                reservationButton(
                  reservationText(
                    context,
                    '管理周五排期|Manage Friday schedule|管理週五排期|จัดการตารางวันศุกร์',
                  ),
                  () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => FridaySchedulePage(
                        storeRef: draft.storeRef,
                        storeName: draft.store.name,
                      ),
                    ),
                  ),
                  outline: true,
                ),
              ],
              const SizedBox(height: 12),
              reservationButton(
                '完成',
                () => Navigator.of(context).pop(ref),
                outline: true,
              ),
            ] else ...[
              if (draft.eligibilityRules.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    togetherRuleSummary(draft.eligibilityRules),
                    style: const TextStyle(color: legacyGold, height: 1.6),
                  ),
                ),
              const SizedBox(height: 24),
              if (q != null) ...[
                Text(
                  draft.backedPublication
                      ? draft.contractRef == null
                            ? '商家官方活动 · 无需押金'
                            : '签约位置活动 · 无需另付押金'
                      : '冻结 APP 余额 ¥${_money(q.depositCents)}',
                  style: const TextStyle(color: legacyPink, fontSize: 22),
                ),
                const SizedBox(height: 12),
                Text(
                  q.malePriceCents != null && q.femalePriceCents != null
                      ? '男士 ¥${_money(q.malePriceCents!)} / 位 · 女士 ¥${_money(q.femalePriceCents!)} / 位'
                      : '票价 ¥${_money(q.priceCents)} / 位',
                  style: const TextStyle(color: legacyGold, fontSize: 16),
                ),
                const SizedBox(height: 20),
                Text(
                  draft.weeklyFriday
                      ? reservationText(
                          context,
                          '首场已选 ${draft.packageCount} 桌。后续每场需在「周五排期」独立预选 ${draft.packageCount} 桌后开放报名。周四 12:00（北京时间）统一配桌，后续报名自动补位。|First session: ${draft.packageCount} tables selected. In Friday schedule, select ${draft.packageCount} tables for each later session to open bookings. Seats are assigned Thursday at 12:00 Beijing time. Later bookings fill open seats automatically.|首場已選 ${draft.packageCount} 桌。後續每場需在「週五排期」獨立預選 ${draft.packageCount} 桌後開放報名。週四 12:00（北京時間）統一配桌，後續報名自動補位。|รอบแรกเลือกไว้ ${draft.packageCount} โต๊ะ แต่ละรอบถัดไปต้องเลือก ${draft.packageCount} โต๊ะในตารางวันศุกร์ก่อนเปิดจอง จัดโต๊ะวันพฤหัสบดี 12:00 น. เวลาปักกิ่ง การจองภายหลังเติมที่ว่างอัตโนมัติ',
                        )
                      : daily
                      ? reservationText(
                          context,
                          '每天同一时段预留相同桌台，报名、分桌和入场券按日期独立。任一天桌台冲突，整批不发布。|The same tables and time are reserved each day. Bookings, seating and tickets are separate for each date. A table conflict on any day stops the entire batch.|每天同一時段預留相同桌台，報名、分桌和入場券按日期獨立。任一天桌台衝突，整批不發布。|จองโต๊ะและเวลาเดิมทุกวัน แยกการสมัคร การจัดโต๊ะ และบัตรเข้าร่วมตามวันที่ หากโต๊ะชนกันวันใดจะไม่เผยแพร่ทั้งชุด',
                        )
                      : draft.backedPublication
                      ? draft.contractRef == null
                            ? '本店官方活动预留真实位置，购买前不公开编号。'
                            : '按本人合同编号发布，参加者购买前可查看位置和已加入人数。'
                      : reservationText(
                          context,
                          '发布时按本桌套餐基础消费冻结 APP 余额。参加者付款并入场核销后，按商家实收金额解冻，最多解冻剩余押金。活动结束后，剩余押金继续冻结，待确认结算。|Publishing places a hold on your app balance for one table’s base package price. After payment and check-in, the venue’s receipts release up to the amount still held. Any remainder stays on hold after the event pending settlement confirmation.|發布時按本桌套餐基礎消費凍結 APP 餘額。參加者付款並入場核銷後，按商家實收金額解凍，最多解凍剩餘押金。活動結束後，剩餘押金繼續凍結，待確認結算。|เมื่อเผยแพร่ ระบบจะกันยอดเงินในแอปตามราคาแพ็กเกจพื้นฐานหนึ่งโต๊ะ เมื่อผู้ร่วมงานชำระเงินและเช็กอินแล้ว ระบบจะคืนตามยอดรับจริงของร้านไม่เกินยอดที่กันไว้ เงินมัดจำคงเหลือหลังจบงานจะยังถูกกันไว้จนกว่าจะยืนยันการชำระบัญชี',
                        ),
                  style: const TextStyle(color: legacyGold, height: 1.6),
                ),
                const SizedBox(height: 12),
                Text(
                  draft.weeklyFriday
                      ? reservationText(
                          context,
                          '实付 1 至 9 人且符合取消条件时，开场前可在「周五排期」取消。未操作则照常开场。|With 1–9 paid guests, eligible sessions may be cancelled in Friday schedule before the start. Otherwise they run as scheduled.|實付 1 至 9 人且符合取消條件時，開場前可在「週五排期」取消。未操作則照常開場。|เมื่อมีผู้ชำระแล้ว 1–9 คนและเข้าเงื่อนไข สามารถยกเลิกในตารางวันศุกร์ก่อนเริ่มได้ หากไม่ดำเนินการจะจัดตามกำหนด',
                        )
                      : draft.backedPublication
                      ? draft.contractRef == null
                            ? reservationText(
                                context,
                                '商家取消普通场须至少提前48小时。参加者实付全额原路退回，退还已抵扣的金币和优惠券，商家无需额外赔付。|Merchants must cancel a one-off event at least 48 hours in advance. Guests receive a full refund to the original payment method and get their redeemed coins and coupons back. No extra compensation is due.|商家取消普通場須至少提前48小時。參加者實付全額原路退回，退還已抵扣的金幣和優惠券，商家無需額外賠付。|ร้านค้าต้องยกเลิกกิจกรรมรอบปกติล่วงหน้าอย่างน้อย 48 ชั่วโมง ผู้เข้าร่วมจะได้รับเงินที่ชำระคืนเต็มจำนวนผ่านช่องทางเดิม พร้อมเหรียญและคูปองที่ใช้ไป ร้านค้าไม่ต้องจ่ายค่าชดเชยเพิ่มเติม',
                              )
                            : '普通取消需至少提前48小时。请按签约桌台和活动时段履约。'
                      : personalCancellationNotice(context),
                  style: const TextStyle(color: legacyGold, height: 1.6),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  activeColor: legacyGold,
                  value: _accepted,
                  onChanged: _busy || _attempted
                      ? null
                      : (v) => setState(() => _accepted = v ?? false),
                  title: Text(
                    draft.backedPublication ? '确认活动价格、位置与发布规则' : '确认活动价格与押金规则',
                    style: TextStyle(color: legacyGold),
                  ),
                ),
              ],
              if (_error != null)
                Text(_error!, style: const TextStyle(color: legacyPink)),
              const SizedBox(height: 20),
              if (_busy)
                const Center(
                  child: CircularProgressIndicator(color: legacyGold),
                ),
              if (!_busy && q == null)
                TextButton(onPressed: _load, child: const Text('重新获取报价')),
              if (q != null)
                reservationButton(
                  _attempted
                      ? '重试确认发布'
                      : daily
                      ? reservationText(
                          context,
                          '确认发布 $days 场|Publish $days sessions|確認發布 $days 場|เผยแพร่ $days รอบ',
                        )
                      : draft.backedPublication
                      ? '确认发布AA邀请'
                      : '确认冻结押金并发布',
                  _busy || !_accepted ? null : _publish,
                ),
            ],
          ],
        ),
      ),
    );
  }
}
