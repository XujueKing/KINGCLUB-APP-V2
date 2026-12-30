import '../../club/presentation/party_publisher_page.dart';
import '../../club/presentation/party_allocation_page.dart';
import '../../club/presentation/friday_schedule_page.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../core/design_system/king_components.dart';
import '../../../core/design_system/king_control_sizes.dart';
import '../../../core/session/secure_session_store.dart';
import '../data/partner_repository.dart';
import 'partner_strings.dart';
import 'partner_terms_page.dart';
import 'partner_risk_page.dart';
import 'partner_dashboard.dart';
import 'partner_messages_page.dart';
import '../../messaging/data/system_notices_controller.dart';
import 'partner_records_page.dart';
import 'partner_permissions_page.dart';
import '../../home/data/home_city_catalog.dart';
import '../../home/data/home_city_location.dart';
import '../../home/presentation/home_city_page.dart';
import 'partner_code_page.dart';
import '../../commerce/presentation/procurement_page.dart';
import '../../club/presentation/reservation_products_page.dart';
import '../../club/presentation/monthly_contracts_page.dart';
import '../../club/presentation/reservation_components.dart';
import 'partner_hosting_page.dart';
import 'partner_tasks_page.dart';
import 'partner_policy_page.dart';
import 'store_party_settings_page.dart';
import 'admission_staff_page.dart';
import 'partner_transfer_page.dart';
import 'partner_withdrawal_page.dart';
import 'partner_withdrawal_history_page.dart';
import 'partner_customer_directory_page.dart';
import '../../scanner/presentation/member_scanner_page.dart';
import '../../auth/domain/auth_repository.dart';

Widget _title(BuildContext context, String value) => Text(
  value,
  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: Colors.white),
);

const _card = Color(0xff202020), _gold = Color(0xffcebea4);

class PartnerPlatformPage extends StatefulWidget {
  const PartnerPlatformPage({
    super.key,
    this.call,
    this.onViewed,
    this.inbox,
    this.avatarPath,
  });
  final SystemNoticesController? inbox;
  final String? avatarPath;
  final VoidCallback? onViewed;
  final PartnerCall? call;
  @override
  State<PartnerPlatformPage> createState() => _PartnerPlatformPageState();
}

class _PartnerPlatformPageState extends State<PartnerPlatformPage> {
  late final PartnerCall call = widget.call ?? PartnerRepository().call;
  PartnerContext? data;
  bool busy = false, failed = false;
  int epoch = 0;
  StreamSubscription<void>? session;
  String t(String key) => partnerText(context, key);
  @override
  void initState() {
    super.initState();
    session = SecureSessionStore.changes.stream.listen((_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null) Navigator.of(context).popUntil((r) => r == route);
      epoch++;
      setState(() {
        data = null;
        busy = false;
        failed = false;
      });
      load();
    });
    widget.inbox?.addListener(noticesChanged);
    load();
  }

  void noticesChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    epoch++;
    session?.cancel();
    widget.inbox?.removeListener(noticesChanged);
    super.dispose();
  }

  Future<void> load() async {
    if (busy) return;
    final generation = ++epoch;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = PartnerContext(await call({'action': 'context'}));
      if (mounted && epoch == generation) {
        setState(() => data = result);
        if (result.partner != null) widget.onViewed?.call();
      }
    } catch (_) {
      if (mounted && epoch == generation) setState(() => failed = true);
    } finally {
      if (mounted && epoch == generation) setState(() => busy = false);
    }
  }

  Future<void> apply() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => _ApplicationPage(call: call)),
    );
    if (mounted) await load();
  }

  void list(String kind) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => {'directory', 'partnersDirectory'}.contains(kind)
          ? PartnerCustomerDirectoryPage(
              call: call,
              partnersOnly: kind == 'partnersDirectory',
            )
          : _PartnerListPage(kind: kind, call: call),
    ),
  );
  void tasks(String kind, {bool management = false}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              PartnerTasksPage(call: call, kind: kind, management: management),
        ),
      );
  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
      backgroundColor: const Color(0xff111111),
      appBar: kingAppBar(
        context: context,
        title: _title(context, t('title')),
        foregroundColor: Colors.white,
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: t('messages'),
            onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      PartnerMessagesPage(call: call, inbox: widget.inbox),
                ),
              );
              if (mounted) {
                await load();
                unawaited(widget.inbox?.refresh());
              }
            },
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_outlined),
                if ((widget.inbox?.summary.partnerUnreadCount ??
                        data?.messageUnreadCount ??
                        0) >
                    0)
                  const Positioned(
                    right: -1,
                    top: -1,
                    child: Icon(
                      Icons.circle,
                      key: ValueKey('partner-message-dot'),
                      color: Colors.redAccent,
                      size: 7,
                    ),
                  ),
              ],
            ),
          ),
        ],
        backgroundColor: const Color(0xff111111),
      ),
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: load,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (busy && d == null)
                const Padding(
                  padding: EdgeInsets.all(64),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (failed)
                _panel(
                  Column(
                    children: [
                      Text(t('failed')),
                      TextButton(
                        onPressed: busy ? null : load,
                        child: Text(t('retry')),
                      ),
                    ],
                  ),
                ),
              if (d != null && d.partner == null) ...[
                _panel(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.handshake_outlined,
                        color: _gold,
                        size: 42,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        t(
                          d.application?['status'] == 'pending'
                              ? 'pending'
                              : d.application?['status'] == 'rejected'
                              ? 'rejected'
                              : 'join',
                        ),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t('intro'),
                        style: const TextStyle(
                          color: Colors.white70,
                          height: 1.5,
                        ),
                      ),
                      if ((d.application?['reason'] as String? ?? '')
                          .isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: Text(d.application!['reason'] as String),
                        ),
                      if (d.application?['status'] != 'pending') ...[
                        const SizedBox(height: 24),
                        _button(t('join'), apply),
                      ],
                    ],
                  ),
                ),
              ],
              if (d?.partner != null) ...[
                PartnerIdentityHeader(
                  data: d!,
                  avatarPath: widget.avatarPath,
                  onIdentity: d.partner!['status'] == 'active'
                      ? () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => PartnerCodePage(call: call),
                          ),
                        )
                      : null,
                ),
                if (d.partner!['status'] == 'suspended')
                  _panel(Text(t('suspended'))),
                _panel(
                  PartnerEarningsCard(
                    data: d,
                    onWithdraw: () => openFinance(false),
                    onTransfer: () => openFinance(true),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: PartnerFeatureTile(
                            label: t('code'),
                            subtitle: t('codeSubtitle'),
                            icon: Icons.qr_code_2,
                            onTap: d.partner!['status'] == 'active'
                                ? () => Navigator.push(
                                    context,
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          PartnerCodePage(call: call),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: PartnerFeatureTile(
                            label: t('tasks'),
                            subtitle: t('tasksSubtitle'),
                            icon: Icons.add,
                            onTap: () => tasks('tasks'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _entries([
                  _entry(
                    'hosting',
                    Icons.event_available_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PartnerHostingPage(call: call),
                      ),
                    ),
                    personal: true,
                  ),
                  _entry(
                    'monthlyTables',
                    Icons.event_seat_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const MonthlyContractsPage(),
                      ),
                    ),
                    personal: true,
                  ),
                  _entry(
                    'myParties',
                    Icons.celebration_outlined,
                    onTap: () => records('parties'),
                    personal: true,
                  ),
                  _entry(
                    'commission',
                    Icons.receipt_long_outlined,
                    onTap: () => tasks('ledger'),
                    personal: true,
                  ),
                  _entry(
                    'withdrawalHistory',
                    Icons.account_balance_outlined,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            PartnerWithdrawalHistoryPage(call: call),
                      ),
                    ),
                    personal: true,
                  ),
                  _entry(
                    'customers',
                    Icons.person_outline,
                    onTap: () => list('customers'),
                    personal: true,
                  ),
                  _entry(
                    'team',
                    Icons.groups_outlined,
                    onTap: () => list('team'),
                    personal: true,
                  ),
                  _entry(
                    'taskRecords',
                    Icons.assignment_outlined,
                    onTap: () => records('task_records'),
                    personal: true,
                  ),
                  _entry(
                    'risk',
                    Icons.policy_outlined,
                    personal: true,
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PartnerRiskPage(call: call),
                        ),
                      );
                      if (mounted) await load();
                    },
                  ),
                  _entry(
                    'terms',
                    Icons.article_outlined,
                    personal: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => PartnerTermsPage(call: call),
                      ),
                    ),
                  ),
                ]),
              ],
              if (d?.hasManagement == true) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 12),
                  child: Text(
                    t('management'),
                    style: const TextStyle(fontSize: 16, color: Colors.white60),
                  ),
                ),
                _entries([
                  if (d!.can('risk.review'))
                    _entry(
                      'riskManagement',
                      Icons.policy_outlined,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PartnerRiskPage(call: call, review: true),
                        ),
                      ),
                    ),
                  if (d.can('withdrawals.review'))
                    _entry(
                      'withdrawReview',
                      Icons.payments_outlined,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              PartnerWithdrawalPage(call: call, review: true),
                        ),
                      ),
                    ),
                  if (d.can('applications.review'))
                    _entry(
                      'applications',
                      Icons.fact_check_outlined,
                      onTap: () => list('applications'),
                    ),
                  if (d.can('tasks.publish'))
                    _entry(
                      'taskManagement',
                      Icons.post_add_outlined,
                      onTap: () => tasks('tasks', management: true),
                    ),
                  if (d.can('messages.publish'))
                    _entry(
                      'publishMessage',
                      Icons.mail_outline,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<bool>(
                          builder: (_) => PartnerMessageComposer(call: call),
                        ),
                      ),
                    ),
                  if (d.can('tasks.review'))
                    _entry(
                      'task_reviews',
                      Icons.assignment_turned_in_outlined,
                      onTap: () => tasks('task_reviews'),
                    ),
                  if (d.can('customers.read'))
                    _entry(
                      'directory',
                      Icons.contacts_outlined,
                      onTap: () => list('directory'),
                    ),
                  if (d.can('customers.read'))
                    _entry(
                      'partnersDirectory',
                      Icons.people_outline,
                      onTap: () => list('partnersDirectory'),
                    ),
                  if (d.admin)
                    _entry(
                      'permissions',
                      Icons.admin_panel_settings_outlined,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => PartnerPermissionsPage(call: call),
                        ),
                      ),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openFinance(bool transfer) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => transfer
            ? PartnerTransferPage(call: call)
            : PartnerWithdrawalPage(call: call),
      ),
    );
    if (mounted) await load();
  }

  void records(String kind) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => PartnerRecordsPage(call: call, kind: kind),
    ),
  );
  Widget _entries(List<Widget> children) => _panel(
    Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, color: Color(0xff353535)),
          children[i],
        ],
      ],
    ),
  );

  Widget _entry(
    String key,
    IconData icon, {
    VoidCallback? onTap,
    String? sub,
    bool personal = false,
  }) => ListTile(
    minTileHeight: 60,
    contentPadding: EdgeInsets.zero,
    leading: personal ? null : Icon(icon, color: _gold),
    title: Text(
      t(key),
      style: const TextStyle(fontSize: 18, color: Colors.white),
    ),
    subtitle: sub == null
        ? null
        : Text(
            sub,
            style: const TextStyle(fontSize: 13, color: Colors.white60),
          ),
    trailing: onTap == null ? null : const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

Widget _panel(Widget child) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Material(
    color: _card,
    borderRadius: BorderRadius.circular(14),
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  ),
);
Widget _button(String label, VoidCallback? onTap) => SizedBox(
  width: double.infinity,
  height: kingControlHeight,
  child: FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: _gold,
      foregroundColor: Colors.black,
    ),
    onPressed: onTap,
    child: Text(label, style: const TextStyle(fontSize: 16)),
  ),
);

class _ApplicationPage extends StatefulWidget {
  const _ApplicationPage({required this.call});
  final PartnerCall call;
  @override
  State<_ApplicationPage> createState() => _ApplicationPageState();
}

class _ApplicationPageState extends State<_ApplicationPage> {
  final intro = TextEditingController();
  final referrerInput = TextEditingController();
  Map<String, dynamic>? referrer;
  bool checkingReferrer = false;
  HomeCity? city = HomeCitySession.current;
  @override
  void initState() {
    super.initState();
    if (city == null) resolveCity();
  }

  Future<void> resolveCity() async {
    try {
      final catalog = await HomeCityCatalog.load();
      final name = await locateHomeCity();
      if (mounted && city == null && pending == null) {
        setState(
          () => city = HomeCitySession.current ?? catalog.namedCity(name),
        );
      }
    } catch (_) {
      /* Manual selection remains available. */
    }
  }

  Future<void> selectCity() async {
    if (busy || pending != null) return;
    final catalog = await HomeCityCatalog.load();
    if (!mounted || busy || pending != null) return;
    final selected = await Navigator.push<HomeCity>(
      context,
      MaterialPageRoute(
        builder: (_) => HomeCityPage(
          catalog: catalog,
          current: city,
          located: HomeCitySession.current,
        ),
      ),
    );
    if (mounted && selected != null && pending == null) {
      setState(() => city = selected);
    }
  }

  final directions = <String>{};
  Map<String, dynamic>? pending;
  Map<String, dynamic>? agreement;
  bool agreed = false;
  bool busy = false;
  String? error;
  String t(String k) => partnerText(context, k);
  @override
  void dispose() {
    intro.dispose();
    referrerInput.dispose();
    super.dispose();
  }

  Future<bool> verifyReferrer({String? code}) async {
    if (busy || checkingReferrer || pending != null) return false;
    final memberId = referrerInput.text.trim().toUpperCase();
    if (code == null && !RegExp(r'^KM[0-9A-Z]{1,62}$').hasMatch(memberId)) {
      setState(() => error = t('invalidReferrer'));
      return false;
    }
    setState(() {
      checkingReferrer = true;
      error = null;
      referrer = null;
    });
    try {
      final result = await widget.call({
        'action': 'referrer',
        if (code != null) 'code': code else 'memberId': memberId,
      });
      if (!mounted) return false;
      final candidate = Map<String, dynamic>.from(result['referrer'] as Map);
      if (!RegExp(r'^KM[0-9A-Z]{1,62}$')
              .hasMatch(candidate['memberId'] as String) ||
          candidate['name'] is! String ||
          candidate['level'] is! int) {
        throw const FormatException('Invalid referrer');
      }
      setState(() {
        referrer = candidate;
        referrerInput.text = candidate['memberId'] as String;
      });
      return true;
    } catch (_) {
      if (mounted) setState(() => error = t('invalidReferrer'));
      return false;
    } finally {
      if (mounted) setState(() => checkingReferrer = false);
    }
  }

  Future<void> scanReferrer() async {
    if (busy || checkingReferrer || pending != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const MemberScannerPage(pickReferrer: true),
      ),
    );
    if (mounted && code != null) await verifyReferrer(code: code);
  }

  Future<void> submit() async {
    if (busy || checkingReferrer) return;
    if (pending == null && (!agreed || agreement == null)) {
      setState(() => error = t('termsRequired'));
      return;
    }
    if (pending == null && (city == null || directions.isEmpty)) {
      setState(() => error = t('required'));
      return;
    }
    if (pending == null &&
        referrerInput.text.trim().isNotEmpty &&
        referrer?['memberId'] != referrerInput.text.trim().toUpperCase()) {
      if (!await verifyReferrer()) return;
      if (!mounted) return;
    }
    pending ??= {
      'action': 'apply',
      'requestId': const Uuid().v4(),
      'city': city!.name,
      'cityCode': city!.code,
      'directions': directions.toList()..sort(),
      'introduction': intro.text.trim(),
      'termsAccepted': true,
      ...agreement!,
      if (referrer != null) 'referrerMemberId': referrer!['memberId'],
    };
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.call(pending!);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() {
          if (e is AuthFailure && e.code == 'PARTNER_TERMS_CHANGED') {
            pending = null;
            agreement = null;
            agreed = false;
            error = t('termsChanged');
          } else {
            error = t('actionFailed');
          }
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> readAgreement() async {
    if (busy || pending != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final value = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PartnerTermsPage(call: widget.call, forApplication: true),
      ),
    );
    if (mounted && value != null) {
      setState(() {
        agreement = value;
        agreed = false;
        error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(context, t('join')),
      backgroundColor: const Color(0xff111111),
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Material(
            color: const Color(0xff1c1c1e),
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey('partner-city-choice'),
              onTap: busy || pending != null ? null : selectCity,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 22,
                ),
                child: Column(
                  children: [
                    Text(
                      t('city'),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      city?.name ?? t('chooseCity'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: Colors.white54,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xff1c1c1e),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('applicationReferrer'),
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('partner-referrer-input'),
                  controller: referrerInput,
                  readOnly: busy || checkingReferrer || pending != null,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 64,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: t('referrerPlaceholder'),
                    hintStyle: const TextStyle(
                      color: Colors.white38,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    counterText: '',
                  ),
                  onChanged: (_) => setState(() => referrer = null),
                  onSubmitted: (_) => verifyReferrer(),
                ),
                Wrap(
                  spacing: 20,
                  runSpacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: busy || checkingReferrer || pending != null
                          ? null
                          : scanReferrer,
                      icon: const Icon(Icons.qr_code_scanner, size: 20),
                      label: Text(t('scanReferrer')),
                    ),
                    TextButton(
                      onPressed: busy || checkingReferrer || pending != null
                          ? null
                          : () => verifyReferrer(),
                      child: Text(
                        checkingReferrer ? t('saving') : t('verifyReferrer'),
                      ),
                    ),
                  ],
                ),
                if (referrer != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '${referrer!['name']} · ${referrer!['memberId']}\n${t('referrerLevel')} ${referrer!['level']}',
                      style: const TextStyle(
                        color: _gold,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  t('directions'),
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final key in ['organize', 'members', 'merchants'])
                      FilterChip(
                        label: Text(t(key)),
                        labelStyle: TextStyle(
                          color: directions.contains(key)
                              ? const Color(0xff111111)
                              : Colors.white70,
                          fontSize: 15,
                        ),
                        backgroundColor: const Color(0xff2b2b2e),
                        selectedColor: _gold,
                        checkmarkColor: const Color(0xff111111),
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        selected: directions.contains(key),
                        onSelected: pending != null
                            ? null
                            : (v) => setState(() {
                                v
                                    ? directions.add(key)
                                    : directions.remove(key);
                              }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            decoration: BoxDecoration(
              color: const Color(0xff1c1c1e),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('experience'),
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: intro,
                  readOnly: pending != null,
                  maxLines: 4,
                  maxLength: 500,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.5,
                  ),
                  cursorColor: _gold,
                  decoration: const InputDecoration(
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    counterStyle: TextStyle(
                      color: Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                error!,
                style: const TextStyle(color: Colors.orangeAccent),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: const ValueKey('partner-terms-checkbox'),
                value: agreed,
                activeColor: _gold,
                checkColor: Colors.black,
                onChanged: busy || pending != null
                    ? null
                    : (value) {
                        if (agreement == null) {
                          readAgreement();
                        } else {
                          setState(() => agreed = value == true);
                        }
                      },
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('agreeTerms'),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('partner-terms-link'),
                        onPressed: busy || pending != null
                            ? null
                            : readAgreement,
                        child: Text(
                          t('terms'),
                          style: const TextStyle(color: _gold, fontSize: 15),
                        ),
                      ),
                      if (agreement != null)
                        Text(
                          '${t('termsVersion')} ${agreement!['termsVersion']}',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _button(
            pending != null ? t('retry') : t('submit'),
            busy || checkingReferrer ? null : submit,
          ),
        ],
      ),
    ),
  );
}

class _PartnerListPage extends StatefulWidget {
  const _PartnerListPage({
    required this.kind,
    required this.call,
    this.teamAccount,
    this.teamName,
  });
  final String kind;
  final String? teamAccount, teamName;
  final PartnerCall call;
  @override
  State<_PartnerListPage> createState() => _PartnerListState();
}

class _PartnerListState extends State<_PartnerListPage> {
  final items = <Map<String, dynamic>>[];
  int page = 0;
  bool busy = false, failed = false, more = true;
  String t(String k) => partnerText(context, k);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final r = await widget.call({
        'action': widget.kind,
        'page': page,
        if (widget.teamAccount != null) 'teamAccount': widget.teamAccount,
      });
      final rows = (r['items'] as List)
          .map((v) => Map<String, dynamic>.from(v as Map))
          .toList();
      if (mounted) {
        setState(() {
          items.addAll(rows);
          page++;
          more = rows.length == 30;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> review(Map<String, dynamic> item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PartnerApplicationReviewForm(item: item, call: widget.call),
      ),
    );
    if (mounted) {
      items.clear();
      page = 0;
      more = true;
      await load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(context, t(widget.kind)),
      foregroundColor: Colors.white,
      centerTitle: true,
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.teamName != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                widget.teamName!,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          if (widget.kind == 'team')
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                t('treeNote'),
                style: const TextStyle(color: Colors.white60),
              ),
            ),
          for (final item in items)
            _panel(
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item['name'] as String),
                subtitle: Text(
                  [item['city'], item['date']].whereType<String>().join('\n'),
                ),
                trailing: widget.kind == 'applications'
                    ? const Icon(Icons.chevron_right)
                    : item['level'] == null
                    ? null
                    : Text('L${item['level']}'),
                onTap: widget.kind == 'applications'
                    ? () => review(item)
                    : widget.kind == 'team'
                    ? () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _PartnerListPage(
                            kind: 'team',
                            call: widget.call,
                            teamAccount: item['ref'] as String,
                            teamName: item['name'] as String,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          if (!busy && !failed && items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Center(child: Text(t('empty'))),
            ),
          if (busy) const Center(child: CircularProgressIndicator()),
          if (failed)
            TextButton(
              onPressed: load,
              child: Text('${t('failed')} · ${t('retry')}'),
            ),
          if (!busy && !failed && more)
            TextButton(onPressed: load, child: Text(t('more'))),
        ],
      ),
    ),
  );
}

class PartnerApplicationReviewForm extends StatefulWidget {
  const PartnerApplicationReviewForm({
    super.key,
    required this.item,
    required this.call,
  });
  final Map<String, dynamic> item;
  final PartnerCall call;
  @override
  State<PartnerApplicationReviewForm> createState() => _ReviewState();
}

class _ReviewState extends State<PartnerApplicationReviewForm> {
  final reason = TextEditingController();
  final reasonFocus = FocusNode();
  bool busy = false;
  Map<String, dynamic>? pending;
  String? error, reasonError;
  String t(String k) => partnerText(context, k);
  @override
  void dispose() {
    reason.dispose();
    reasonFocus.dispose();
    super.dispose();
  }

  Future<void> send(String decision) async {
    if (busy || widget.item['status'] != 'pending') return;
    final note = reason.text.trim();
    if (pending == null && decision == 'rejected' && note.isEmpty) {
      setState(() => reasonError = t('rejectReasonRequired'));
      reasonFocus.requestFocus();
      return;
    }
    pending ??= {
      'action': 'review',
      'requestId': const Uuid().v4(),
      'applicationRef': widget.item['ref'],
      'decision': decision,
      'reason': note.isEmpty ? t('approvalReason') : note,
    };
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
      reasonError = null;
    });
    try {
      await widget.call(pending!);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => error = t('actionFailed'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: kingAppBar(
      context: context,
      title: _title(context, t('applications')),
      backgroundColor: const Color(0xFF111111),
      centerTitle: true,
    ),
    backgroundColor: const Color(0xFF111111),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.item['name'] as String,
          style: const TextStyle(fontSize: 22),
        ),
        Text('${widget.item['city']}'),
        Text('${widget.item['introduction']}'),
        Text(
          (widget.item['directions'] as List? ?? [])
              .map((v) => t('$v'))
              .join(' · '),
        ),
        const SizedBox(height: 12),
        Text(t(widget.item['status'] as String)),
        const SizedBox(height: 16),
        Text(
          t('applicationReferrer'),
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(height: 8),
        if (widget.item['referrer'] is Map)
          Text(
            '${widget.item['referrer']['name']}\n${widget.item['referrer']['memberId']} · ${t('referrerLevel')} ${widget.item['referrer']['level']}',
            style: const TextStyle(fontSize: 17, height: 1.5),
          )
        else
          Text(t('directApplication'), style: const TextStyle(fontSize: 16)),
        if (widget.item['status'] != 'pending')
          Text('${widget.item['reason'] ?? ''}'),
        if (widget.item['status'] == 'pending') ...[
          const SizedBox(height: 20),
          TextField(
            key: const ValueKey('partner-review-reason'),
            controller: reason,
            focusNode: reasonFocus,
            readOnly: pending != null,
            maxLength: 300,
            onChanged: (_) {
              if (reasonError != null) setState(() => reasonError = null);
            },
            decoration: InputDecoration(
              labelText: t('reviewReason'),
              helperText: t('applicationReviewHint'),
              helperMaxLines: 2,
              errorText: reasonError,
            ),
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: Colors.redAccent)),
          const SizedBox(height: 20),
          _button(
            busy
                ? t('reviewSubmitting')
                : pending == null
                ? t('approve')
                : t('retry'),
            busy ? null : () => send('approved'),
          ),
          if (pending == null) ...[
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: kingControlHeight,
              child: OutlinedButton(
                key: const ValueKey('partner-review-reject'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _gold,
                  side: const BorderSide(color: _gold),
                  shape: kingActionButtonShape,
                  textStyle: const TextStyle(fontSize: 16),
                ),
                onPressed: busy ? null : () => send('rejected'),
                child: Text(t('reject')),
              ),
            ),
          ],
        ],
      ],
    ),
  );
}

class _MerchantPage extends StatefulWidget {
  const _MerchantPage({required this.store, required this.call});
  final Map<String, dynamic> store;
  final PartnerCall call;
  @override
  State<_MerchantPage> createState() => _MerchantState();
}

class _MerchantState extends State<_MerchantPage> {
  late Future<Map<String, dynamic>> result = widget.call({
    'action': 'merchant',
    'storeRef': widget.store['ref'],
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(context, partnerText(context, 'merchant')),
      centerTitle: true,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: partnerText(context, 'title'),
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.swap_horiz),
        ),
      ],
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: result,
      builder: (c, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(
                () => result = widget.call({
                  'action': 'merchant',
                  'storeRef': widget.store['ref'],
                }),
              ),
              child: Text(partnerText(c, 'retry')),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final store = s.data!['store'] as Map;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.storefront_outlined, color: _gold, size: 40),
                  const SizedBox(height: 16),
                  Text(
                    store['name'] as String,
                    style: const TextStyle(fontSize: 22),
                  ),
                  const SizedBox(height: 16),
                  Text('${partnerText(c, 'address')}\n${store['address']}'),
                  const SizedBox(height: 16),
                  Text('${partnerText(c, 'currency')} · ${store['currency']}'),
                  if (store['currency'] == 'CNY') ...[
                    const SizedBox(height: 20),
                    _button(
                      partnerText(c, 'commissionPolicy'),
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PartnerPolicyPage(
                            call: widget.call,
                            storeRef: widget.store['ref'] as String,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _button(
              reservationText(
                c,
                '活动管理员|Activity managers|活動管理員|ผู้จัดการกิจกรรม',
              ),
              () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => _ActivityAccess(
                    store: widget.store,
                    call: widget.call,
                    owner: true,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              reservationText(
                c,
                '发布AA邀请|Publish AA invitation|發布AA邀請|เผยแพร่คำเชิญ AA',
              ),
              () => Navigator.of(context).push<String>(
                MaterialPageRoute(
                  builder: (_) => PartyPublisherPage(
                    storeRef: widget.store['ref'] as String,
                  ),
                ),
              ),
            ),
            if (store['currency'] == 'CNY') ...[
              const SizedBox(height: 20),
              _button(
                storePartySettingsTitle(c),
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => StorePartySettingsPage(
                      storeRef: widget.store['ref'] as String,
                      storeName: store['name'] as String,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            _button(
              admissionStaffTitle(c),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AdmissionStaffPage(
                    storeRef: widget.store['ref'] as String,
                    storeName: store['name'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              reservationText(c, '周五排期|Friday schedule|週五排期|ตารางวันศุกร์'),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => FridaySchedulePage(
                    storeRef: widget.store['ref'] as String,
                    storeName: store['name'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              reservationText(
                c,
                '活动分座|Activity seating|活動分座|จัดที่นั่งกิจกรรม',
              ),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PartyAllocationPage(
                    storeRef: widget.store['ref'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              reservationText(c, '预订产品|Reservation products|預訂產品|รายการจอง'),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ReservationProductsPage(
                    storeRef: widget.store['ref'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              partnerText(c, 'hosting'),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PartnerHostingPage(
                    call: widget.call,
                    storeRef: widget.store['ref'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              partnerText(c, 'monthlyTasks'),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => MonthlyContractsPage(
                    storeRef: widget.store['ref'] as String,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _button(
              procurementText(c, [
                '采购审批 / 清单',
                'Procurement approval / list',
                '採購審批 / 清單',
                'อนุมัติ / รายการจัดซื้อ',
              ]),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ProcurementPage(storeRef: widget.store['ref'] as String),
                ),
              ),
            ),
            Text(
              partnerText(c, 'merchantNote'),
              style: const TextStyle(color: Colors.white60, height: 1.5),
            ),
            const SizedBox(height: 20),
            _button(
              partnerText(c, 'publishTask'),
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PartnerTasksPage(
                    call: widget.call,
                    storeRef: widget.store['ref'] as String,
                    management: true,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> openMerchantPlatform(
  BuildContext context,
  List<Map<String, dynamic>> stores, {
  PartnerCall? call,
}) async {
  if (stores.isEmpty) return;
  final api = call ?? PartnerRepository().call;
  Map<String, dynamic>? selected;
  if (stores.length == 1) {
    selected = stores.single;
  } else {
    selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: _card,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final store in stores)
              ListTile(
                leading: const Icon(Icons.storefront_outlined, color: _gold),
                title: Text(store['name'] as String),
                onTap: () => Navigator.pop(c, store),
              ),
          ],
        ),
      ),
    );
  }
  if (!context.mounted || selected == null) return;
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (_) => selected!['activityOnly'] == true
          ? _ActivityAccess(store: selected, call: api, owner: false)
          : _MerchantPage(store: selected, call: api),
    ),
  );
}

class _ActivityAccess extends StatefulWidget {
  const _ActivityAccess({
    required this.store,
    required this.call,
    required this.owner,
  });
  final Map<String, dynamic> store;
  final PartnerCall call;
  final bool owner;
  @override
  State<_ActivityAccess> createState() => _ActivityAccessState();
}

class _ActivityAccessState extends State<_ActivityAccess> {
  final member = TextEditingController();
  String get shop => widget.store['ref'] as String;
  String get name => widget.store['name'] as String;
  String t(String s) => reservationText(context, s);
  String get scope => t(
    '发布活动、周五排期、选桌与开售|Publish events, schedule Fridays, select tables and open bookings|發佈活動、週五排期、選桌與開售|เผยแพร่กิจกรรม จัดตารางวันศุกร์ เลือกโต๊ะและเปิดจอง',
  );
  List<String> managers = [];
  bool busy = false, failed = false;
  @override
  void initState() {
    super.initState();
    if (widget.owner) load();
  }

  @override
  void dispose() {
    member.dispose();
    super.dispose();
  }

  Future<void> load({String? id, bool enable = false}) async {
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final result = await widget.call({
        'action': id == null ? 'activity_managers' : 'activity_manager_set',
        'storeRef': shop,
        if (id != null) ...{'memberId': id, 'enabled': enable},
      });
      if (!mounted) return;
      managers = (result['managers'] as List).cast<String>();
      if (enable) member.clear();
    } catch (_) {
      failed = true;
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  Future<void> change(String id, bool enable) async {
    if (!RegExp(r'^KM[0-9A-Z]{1,62}$').hasMatch(id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              '请填写正确的会员号|Enter a valid member ID|請填寫正確的會員號|กรอกรหัสสมาชิกที่ถูกต้อง',
            ),
          ),
        ),
      );
      return;
    }
    final label = enable ? t('授权|Grant|授權|อนุญาต') : t('撤销|Revoke|撤銷|เพิกถอน');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$label · $id'),
        content: Text('$name\n$scope'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (mounted && ok == true) await load(id: id, enable: enable);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(
        context,
        t('活动管理员|Activity managers|活動管理員|ผู้จัดการกิจกรรม'),
      ),
      centerTitle: true,
      foregroundColor: Colors.white,
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          name,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        Text(scope, style: const TextStyle(color: _gold)),
        const SizedBox(height: 24),
        if (widget.owner) ...[
          TextField(
            controller: member,
            enabled: !busy,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: t('会员号|Member ID|會員號|รหัสสมาชิก'),
              hintText: 'KM…',
            ),
          ),
          const SizedBox(height: 16),
          _button(
            t('添加管理员|Add manager|新增管理員|เพิ่มผู้จัดการ'),
            busy ? null : () => change(member.text.trim().toUpperCase(), true),
          ),
          if (busy) const LinearProgressIndicator(),
          if (failed)
            TextButton(
              onPressed: () => load(),
              child: Text(
                t(
                  '操作失败，核对权限和会员号后点击刷新|Check access and member ID, tap to reload|操作失敗，核對權限和會員號後點擊刷新|ตรวจสอบรหัสและสิทธิ์ แตะเพื่อรีเฟรช',
                ),
              ),
            ),
          for (final id in managers)
            ListTile(
              title: Text(id),
              trailing: TextButton(
                onPressed: busy ? null : () => change(id, false),
                child: Text(t('撤销|Revoke|撤銷|เพิกถอน')),
              ),
            ),
        ] else ...[
          _button(
            t('发布AA邀请|Publish AA invitation|發布AA邀請|เผยแพร่คำเชิญ AA'),
            () => Navigator.push(
              context,
              MaterialPageRoute<String>(
                builder: (_) => PartyPublisherPage(storeRef: shop),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _button(
            t('周五排期|Friday schedule|週五排期|ตารางวันศุกร์'),
            () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    FridaySchedulePage(storeRef: shop, storeName: name),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
