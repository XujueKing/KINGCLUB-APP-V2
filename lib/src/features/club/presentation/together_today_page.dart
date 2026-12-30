import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../core/formatters/money.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_language.dart';
import '../../../core/design_system/king_notice.dart';
import '../../../core/session/member_qr_memory.dart';
import '../../../core/session/secure_session_store.dart';
import '../data/together_feed.dart';
import '../data/together_hosted.dart';
import '../data/together_play.dart';
import '../data/together_read_history.dart';
import '../data/together_store.dart';
import 'together_receipt_details.dart';
import 'together_activity_content.dart' show TogetherStatusBarShade;
import 'together_activity_page.dart';
import 'together_hosted_page.dart';
import 'together_play_page.dart';

class TogetherTodayPage extends StatefulWidget {
  const TogetherTodayPage({
    super.key,
    required this.repository,
    required this.cityCode,
    required this.cityName,
    required this.onHome,
    required this.onSelectCity,
    this.onCreatePersonal,
    required this.onJoin,
    required this.onAdmission,
    required this.stores,
    this.account,
    this.readHistory,
    this.avatar,
  });
  final TogetherPlayRepository repository;
  final TogetherStoreRepository stores;
  final String cityCode, cityName;
  final VoidCallback onHome, onSelectCity;
  final Future<bool> Function()? onCreatePersonal;
  final Future<void> Function(TogetherParty) onJoin, onAdmission;
  final String? account;
  final TogetherReadHistory? readHistory;
  final ImageProvider? avatar;
  @override
  State<TogetherTodayPage> createState() => _TogetherTodayPageState();
}

class _TogetherTodayPageState extends State<TogetherTodayPage>
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  final _seen = <String>{};
  final _cardKeys = <String, GlobalKey>{};
  List<TogetherParty> _items = [];
  TogetherReadHistory? _readHistory;
  File? _avatar;
  ImageProvider? _viewerAvatar;
  String? _next, _error, _storeRef, _storeName, _openingRef;
  DateTime? _date;
  int _epoch = 0;
  bool _loading = true, _more = false, _navigating = false;
  String _t(String a, String b, String c, String d) =>
      kingText(Localizations.localeOf(context), [a, b, c, d]);
  TogetherFeedRepository get _feed =>
      widget.repository as TogetherFeedRepository;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scroll.addListener(_scrolled);
    _load();
    _presentation();
  }

  @override
  void didUpdateWidget(TogetherTodayPage old) {
    super.didUpdateWidget(old);
    if (old.cityCode != widget.cityCode ||
        old.repository != widget.repository) {
      _storeRef = null;
      _storeName = null;
      _items = [];
      _cardKeys.clear();
      _load();
    }
  }

  Future<void> _presentation() async {
    try {
      final session = await SecureSessionStore().readSession();
      final account =
          widget.account ??
          (session?['account'] as Map?)?['userAccount'] as String?;
      if (account != null) {
        _readHistory = widget.readHistory ?? TogetherReadHistory(account);
        final refs = await _readHistory!.load();
        if (mounted) setState(() => _seen.addAll(refs));
      }
      if (!mounted || widget.avatar != null) return;
      if (MemberQrMemory.avatar != null) {
        setState(() => _avatar = MemberQrMemory.avatar);
        return;
      }
    } catch (_) {
      /* No sample avatar, account or viewed entitlement fallback. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_loading && !_navigating) {
      _load();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  void _scrolled() {
    if (_scroll.position.extentAfter < 450 &&
        _next != null &&
        !_loading &&
        !_more) {
      _load(more: true);
    }
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_next == null || _more || _loading)) return;
    final epoch = more ? _epoch : ++_epoch;
    setState(() {
      if (more) {
        _more = true;
      } else {
        _loading = true;
        _next = null;
      }
      _error = null;
    });
    try {
      final result = await _feed.feed(
        view: TogetherFeedView.recommendations,
        cityCode: widget.cityCode,
        storeRef: _storeRef,
        date: _date,
        after: more ? _next : null,
      );
      if (!mounted || epoch != _epoch) return;
      final active = result.items.where((p) => p.visibleInFeed).toList();
      final previous = more ? _items : <TogetherParty>[];
      setState(() {
        final ids = previous.map((p) => p.ref).toSet();
        _items = [...previous, ...active.where((p) => ids.add(p.ref))];
        _items.sort((a, b) => a.startsAt.compareTo(b.startsAt));
        _next = result.next;
        if (result.avatarBytes != null) {
          _viewerAvatar = MemoryImage(result.avatarBytes!);
        }
        if (!more) {
          _cardKeys.removeWhere((ref, _) => !_items.any((p) => p.ref == ref));
        }
      });
    } catch (_) {
      if (mounted && epoch == _epoch) {
        setState(() => _error = more ? '更多活动加载失败' : '暂时无法加载活动');
      }
    } finally {
      if (mounted && epoch == _epoch) {
        setState(() {
          _loading = false;
          _more = false;
        });
      }
    }
  }

  void _updateParty(TogetherParty party) {
    if (!mounted) return;
    setState(() {
      _items = _items.map((p) => p.ref == party.ref ? party : p).toList();
    });
  }

  Future<void> _open(
    TogetherParty party, {
    bool initialReadComplete = false,
  }) async {
    if (_navigating) return;
    final box =
        _cardKeys[party.ref]?.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (box == null || !box.hasSize) return;
    setState(() {
      _navigating = true;
      _openingRef = party.ref;
    });
    var changed = false;
    try {
      await openTogetherActivity(
        context,
        party: party,
        repository: widget.repository,
        feed: _items,
        initialReadComplete: initialReadComplete,
        viewerAvatar: _viewerAvatar,
        onJoin: (value) async {
          changed = true;
          await widget.onJoin(value);
        },
        onLoaded: _updateParty,
        onAdmission: widget.onAdmission,
        onViewed: () {
          if (!mounted || party.scheduleOnly) return;
          setState(() => _seen.add(party.ref));
          unawaited(_readHistory?.mark(party.ref) ?? Future<void>.value());
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _navigating = false;
          _openingRef = null;
        });
        if (changed) await _load();
      }
    }
  }

  ({String label, VoidCallback onTap}) _cardAction(TogetherParty party) {
    void open() => _open(party);
    void act() => _action(party);
    if (party.admissionUsed) return (label: '已入场', onTap: open);
    if (party.weeklyFriday) {
      final label = party.hasAdmissionTicket
          ? '已预定'
          : party.bookingStatus == 'paying'
          ? '核对付款'
          : party.bookingClosed
          ? '已截止'
          : party.bookingUnavailable
          ? '查看'
          : '预定';
      return (label: label, onTap: open);
    }
    if (party.hasEnded || !_seen.contains(party.ref)) {
      return (label: '查看', onTap: open);
    }
    if (party.hasActiveTicket) return (label: '入场券', onTap: act);
    if (party.bookingStatus == 'paying') return (label: '核对付款', onTap: act);
    if (party.bookingStatus == 'refunded') return (label: '已退款', onTap: open);
    if (party.actionState != TogetherJoinState.available) {
      return (label: party.actionLabel, onTap: open);
    }
    return party.canAct
        ? (label: '加入', onTap: act)
        : (label: '查看', onTap: open);
  }

  Future<void> _action(TogetherParty party) async {
    if (_navigating) return;
    _navigating = true;
    try {
      // A refreshed recommendation has no seating plan or personal quote.
      if (!party.hasActiveTicket && party.bookingStatus != 'paying') {
        final epoch = _epoch;
        party = await widget.repository.detail(party.ref);
        if (!mounted || epoch != _epoch) return;
        _updateParty(party);
      }
      if (party.hasActiveTicket) {
        await widget.onAdmission(party);
      } else if (party.bookingStatus == 'paying' || party.canAct) {
        await widget.onJoin(party);
      } else {
        _navigating = false;
        await _open(party, initialReadComplete: true);
        return;
      }
    } catch (_) {
      if (mounted) KingNotice.of(context).show('暂时无法打开活动，请重试');
      return;
    } finally {
      _navigating = false;
    }
    if (mounted) await _load();
  }

  Future<void> _time() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(_t('今日推荐', 'Today’s picks', '今日推薦', 'แนะนำวันนี้')),
              selected: _date == null,
              onTap: () => Navigator.pop(context, 0),
            ),
            ListTile(
              title: Text(_t('指定日期', 'Choose a date', '指定日期', 'เลือกวันที่')),
              onTap: () => Navigator.pop(context, 1),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 0) {
      setState(() {
        _date = null;
        _items = [];
      });
      await _load();
      return;
    }
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 3),
    );
    if (date != null && mounted) {
      setState(() {
        _date = date;
        _items = [];
      });
      await _load();
    }
  }

  Future<void> _store() async {
    try {
      final city = widget.cityCode;
      final stores = await widget.stores.list(cityCode: city);
      if (!mounted || city != widget.cityCode) return;
      final selected = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .65,
            child: ListView(
              children: [
                ListTile(
                  title: Text(_t('全部商店', 'All stores', '全部商店', 'ทุกร้าน')),
                  onTap: () => Navigator.pop(context, ''),
                ),
                ...stores
                    .where((s) => s.cityCode == city)
                    .map(
                      (s) => ListTile(
                        title: Text(s.name),
                        subtitle: Text(s.address),
                        selected: s.ref == _storeRef,
                        onTap: () => Navigator.pop(context, s.ref),
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
      if (selected == null || !mounted || city != widget.cityCode) return;
      setState(() {
        _storeRef = selected.isEmpty ? null : selected;
        _storeName = stores.where((s) => s.ref == selected).firstOrNull?.name;
        _items = [];
      });
      await _load();
    } catch (_) {
      if (mounted) KingNotice.of(context).show('暂时无法加载商店，请重试');
    }
  }

  Future<void> _account(String view) async {
    if (_navigating) return;
    _navigating = true;
    var refresh = view != 'hosted';
    try {
      if (view == 'personal') {
        refresh = await widget.onCreatePersonal!();
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => view == 'hosted'
              ? TogetherHostedPage(
                  repository: widget.repository as TogetherHostedRepository,
                )
              : TogetherMemberActivityPage(
                  repository: _feed,
                  view: TogetherFeedView.values.byName(view),
                  onAdmission: widget.onAdmission,
                  onJoin: widget.onJoin,
                ),
        ),
      );
    } finally {
      _navigating = false;
      if (mounted && refresh) await _load();
    }
  }

  PopupMenuItem<String> _item(String value, String label, [String? current]) =>
      PopupMenuItem(
        value: value,
        child: Row(
          children: [
            Text(label),
            if (current != null) ...[
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  current,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ),
            ],
          ],
        ),
      );
  Widget _header() => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      PopupMenuButton<String>(
        key: const ValueKey('today-menu'),
        position: PopupMenuPosition.under,
        onSelected: (value) {
          switch (value) {
            case 'home':
              widget.onHome();
            case 'city':
              widget.onSelectCity();
            case 'store':
              _store();
            case 'time':
              _time();
          }
        },
        itemBuilder: (_) => [
          _item('home', _t('返回首页', 'Home', '返回首頁', 'หน้าหลัก')),
          _item(
            'city',
            _t('切换城市', 'Change city', '切換城市', 'เปลี่ยนเมือง'),
            widget.cityName,
          ),
          _item(
            'store',
            _t('切换商店', 'Change store', '切換商店', 'เปลี่ยนร้าน'),
            _storeName ?? _t('全部商店', 'All stores', '全部商店', 'ทุกร้าน'),
          ),
          _item(
            'time',
            _t('选择时间', 'Choose time', '選擇時間', 'เลือกเวลา'),
            _date == null
                ? _t('今日推荐', 'Today’s picks', '今日推薦', 'แนะนำวันนี้')
                : '${_date!.year}.${_date!.month}.${_date!.day}',
          ),
        ],
        child: Text(
          _t('推荐', 'Discover', '推薦', 'แนะนำ'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            height: 1.3,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
        ),
      ),
      PopupMenuButton<String>(
        key: const ValueKey('today-avatar-menu'),
        position: PopupMenuPosition.under,
        onSelected: (view) {
          if (view == 'home') {
            widget.onHome();
          } else {
            _account(view);
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'tickets',
            child: Text(
              _t('可用活动券', 'Available tickets', '可用活動券', 'บัตรที่ใช้ได้'),
            ),
          ),
          PopupMenuItem(
            value: 'history',
            child: Text(
              _t('历史加入活动', 'Activity history', '歷史加入活動', 'กิจกรรมที่ผ่านมา'),
            ),
          ),
          PopupMenuItem(
            value: 'purchases',
            child: Text(_t('购买记录', 'Purchases', '購買記錄', 'ประวัติการซื้อ')),
          ),
          if (widget.onCreatePersonal != null)
            PopupMenuItem(
              value: 'personal',
              child: Text(
                _t('发起个人组局', 'Host an event', '發起個人組局', 'จัดกิจกรรมส่วนตัว'),
              ),
            ),
          if (widget.repository is TogetherHostedRepository)
            PopupMenuItem(
              value: 'hosted',
              child: Text(TogetherHostedPage.title(context)),
            ),
          PopupMenuItem(
            value: 'home',
            child: Text(_t('返回首页', 'Home', '返回首頁', 'หน้าหลัก')),
          ),
        ],
        child: SizedBox.square(
          dimension: 44,
          child: ClipOval(
            child: widget.avatar != null
                ? Image(
                    image: widget.avatar!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.person_outline),
                  )
                : _viewerAvatar != null
                ? Image(
                    image: _viewerAvatar!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.person_outline),
                  )
                : _avatar != null
                ? Image.file(
                    _avatar!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(Icons.person_outline),
                  )
                : const ColoredBox(
                    color: Color(0xFF292929),
                    child: Icon(Icons.person_outline, color: Colors.white60),
                  ),
          ),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          RefreshIndicator.noSpinner(
            onRefresh: _load,
            child: ListView.builder(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, safe + 68, 20, 30),
              itemCount: _items.length + 1,
              itemBuilder: (context, index) {
                if (index == _items.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 30),
                    child: Center(
                      child: _loading || _more
                          ? const SizedBox.shrink()
                          : _error != null
                          ? TextButton(
                              onPressed: () => _load(
                                more: _items.isNotEmpty && _next != null,
                              ),
                              child: Text('$_error · 重试'),
                            )
                          : _items.isEmpty
                          ? Text(
                              _t(
                                '当前没有可选活动',
                                'No activities available',
                                '目前沒有可選活動',
                                'ยังไม่มีกิจกรรม',
                              ),
                              style: const TextStyle(color: Colors.white60),
                            )
                          : const SizedBox.shrink(),
                    ),
                  );
                }
                final party = _items[index];
                final action = _cardAction(party);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: ExcludeSemantics(
                    excluding: _openingRef != null && _openingRef != party.ref,
                    child: Opacity(
                      key: ValueKey('today-card-visibility-${party.ref}'),
                      opacity: _openingRef == null || _openingRef == party.ref
                          ? 1
                          : 0,
                      child: Hero(
                        tag: togetherActivityHeroTag(party.ref),
                        curve: Curves.linear,
                        reverseCurve: Curves.linear,
                        createRectTween: togetherActivityRectTween,
                        placeholderBuilder: togetherActivityPlaceholder,
                        transitionOnUserGestures: true,
                        child: RepaintBoundary(
                          key: _cardKeys.putIfAbsent(
                            party.ref,
                            () => GlobalKey(),
                          ),
                          child: TogetherAvailableRow(
                            party: party,
                            edgeInset: false,
                            showHeading: false,
                            showAction: true,
                            blurFooter: false,
                            actionLabel: action.label,
                            onTap: () => _open(party),
                            onStore: () => openTogetherStore(
                              context,
                              party: party,
                              repository: widget.repository,
                              onJoin: widget.onJoin,
                              onAdmission: widget.onAdmission,
                            ),
                            onAction: action.onTap,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          AnimatedBuilder(
            animation: _scroll,
            child: _header(),
            builder: (context, header) {
              final alpha = _openingRef != null
                  ? 0.0
                  : (1 - (_scroll.hasClients ? _scroll.offset : 0) / 32).clamp(
                      0.0,
                      1.0,
                    );
              return Positioned(
                top: safe + 8,
                left: 20,
                right: 20,
                child: IgnorePointer(
                  ignoring: alpha <= .05,
                  child: ExcludeSemantics(
                    excluding: alpha <= .05,
                    child: ExcludeFocus(
                      excluding: alpha <= .05,
                      child: Opacity(
                        key: const ValueKey('today-header-visibility'),
                        opacity: alpha,
                        child: header,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          const TogetherStatusBarShade(),
        ],
      ),
    );
  }
}

String togetherRecordStatus(TogetherParty party) {
  final receipt = party.myReceipt;
  if (receipt != null) {
    switch (receipt.refundStatus) {
      case 'review':
        return '退款待人工核对';
      case 'processing':
        return '退款中';
      case 'refunded':
        final removed = receipt.compensationMinor != null;
        if ((receipt.refundMinor ?? 0) > 0) {
          return removed ? '已移除 · 已退款' : '已退款';
        }
        if ((receipt.returnedCoins ?? 0) > 0 || receipt.couponRestored) {
          return removed ? '已移除 · 权益已退回' : '权益已退回';
        }
        return removed ? '已移除' : '已取消';
    }
  }
  return switch (party.bookingRecordStatus) {
    'paid' when party.admissionUsed => '已使用',
    'paid' when receipt?.method == 'free' =>
      party.hasEnded ? '已报名 · 入场券已过期' : '已报名',
    'paid' when party.hasEnded => '已付款 · 入场券已过期',
    'paid' => '已付款',
    'pending' => party.bookingPayableMinor == 0 ? '待确认报名' : '待付款',
    'expired' => '已截止 · 未完成报名',
    'paying' => '付款确认中',
    'refunding' => '退款中',
    'refunded' => '已退款',
    'cancelled' => '已取消',
    _ => '记录详情',
  };
}

class TogetherMemberActivityPage extends StatefulWidget {
  const TogetherMemberActivityPage({
    super.key,
    required this.repository,
    required this.view,
    required this.onAdmission,
    required this.onJoin,
  });
  final TogetherFeedRepository repository;
  final TogetherFeedView view;
  final Future<void> Function(TogetherParty) onAdmission, onJoin;
  @override
  State<TogetherMemberActivityPage> createState() =>
      _TogetherMemberActivityPageState();
}

class _TogetherMemberActivityPageState
    extends State<TogetherMemberActivityPage> {
  List<TogetherParty> _items = [];
  String? _next, _error;
  bool _loading = true;
  String get _title => switch (widget.view) {
    TogetherFeedView.tickets => '可用活动券',
    TogetherFeedView.history => '历史加入活动',
    _ => '购买记录',
  };
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more && (_loading || _next == null)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.repository.feed(
        view: widget.view,
        after: more ? _next : null,
      );
      if (mounted) {
        setState(() {
          final previous = more ? _items : <TogetherParty>[];
          final refs = previous.map((p) => p.ref).toSet();
          _items = [...previous, ...page.items.where((p) => refs.add(p.ref))];
          _next = page.next;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法加载，请重试');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: kingAppBar(context: context, title: Text(_title)),
    body: RefreshIndicator.noSpinner(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ..._items.map(
            (party) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: widget.view == TogetherFeedView.tickets
                  ? TogetherPartyCard(
                      party: party,
                      onTap: () async {
                        await widget.onAdmission(party);
                        if (mounted) await _load();
                      },
                    )
                  : Card(
                      child: ExpansionTile(
                        title: Text(party.theme),
                        subtitle: Text(
                          '${togetherTimeRange(party)}\n${party.storeName}',
                        ),
                        children: [
                          ListTile(
                            title: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              children: [
                                Text(togetherRecordStatus(party)),
                                if (party.myReceipt case final receipt?)
                                  Text('实付 ¥${moneyCents(receipt.paidMinor)}')
                                else if (party.bookingPayableMinor != null)
                                  Text(
                                    party.bookingPayableMinor == 0
                                        ? '免费'
                                        : '报价 ¥${moneyCents(party.bookingPayableMinor!)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                              ],
                            ),
                            subtitle: party.myReceipt != null
                                ? TogetherReceiptDetails(
                                    party: party,
                                    receipt: party.myReceipt!,
                                  )
                                : Text(
                                    party.bookingRef ??
                                        party.ticketNumber ??
                                        '',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                          ),
                          if (party.hasActiveTicket)
                            TextButton(
                              onPressed: () async {
                                await widget.onAdmission(party);
                                if (mounted) await _load();
                              },
                              child: const Text('查看入场券'),
                            ),
                          if (party.bookingRecordStatus == 'paying' ||
                              (party.bookingRecordStatus == 'pending' &&
                                  party.bookingOpen))
                            TextButton(
                              onPressed: () async {
                                if (party.bookingRecordStatus == 'pending') {
                                  await openInvitedTogetherActivity(
                                    context,
                                    party.ref,
                                  );
                                } else {
                                  await widget.onJoin(party);
                                }
                                if (mounted) await _load();
                              },
                              child: Text(
                                party.bookingStatus == 'paying'
                                    ? '核对付款'
                                    : party.bookingPayableMinor == 0
                                    ? '确认报名'
                                    : '继续付款',
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ),
          if (_loading)
            const SizedBox.shrink()
          else if (_error != null)
            TextButton(
              onPressed: () => _load(more: _items.isNotEmpty && _next != null),
              child: Text(_error!),
            )
          else if (_items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('暂无记录', style: TextStyle(color: Colors.white60)),
              ),
            )
          else if (_next != null)
            TextButton(
              onPressed: () => _load(more: true),
              child: const Text('加载更多'),
            ),
        ],
      ),
    ),
  );
}
