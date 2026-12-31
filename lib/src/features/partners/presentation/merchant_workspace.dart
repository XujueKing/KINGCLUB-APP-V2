part of 'partner_platform_page.dart';

const _facade = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 150" fill="none" stroke="#d6ae77" stroke-width=".8" stroke-linejoin="round">
<defs>

 <linearGradient id="glass" x2="0%" y2="100%"><stop stop-color="#f5c17d" stop-opacity=".42"/><stop offset="1" stop-color="#e0a257" stop-opacity="0"/></linearGradient>
 <g id="window"><path d="M0 100V20a15 15 0 0 1 30 0v80Z" fill="url(#glass)"/><path d="M3 100V20a12 12 0 0 1 24 0v80M0 21h30M15 5v95M0 43h30M5 9l10 12L25 9"/></g>
</defs>
<g transform="matrix(1 -0.21256 0 1 146 6)">
<path d="M-155 0H0v137h-155Z" fill="#382c21"/><path d="M-155 4H0v28h-155Z" fill="#513e2c"/>
<rect x="-87" y="7" width="82" height="22" fill="#30251c"/>
<path stroke="#ffe0a8" stroke-width="1" d="M-76 14v8m5-8-5 4 5 4m4-8v8m4 0v-8l6 8v-8m9 1q-6-3-6 3t6 3v-3h-3m16-3q-6-3-6 3t6 3m3-7v8h5m2-8v5q0 6 5 2v-7m3 0v8h3q5-2 0-4 5-2 0-4h-3m0 4h3"/>
<path d="M-157 32H0l5 7h-162zm0 7H5v3h-162Z" fill="#88633f"/>
<g transform="translate(-39 43)"><use href="#window"/></g><g transform="translate(-79 43)"><use href="#window"/></g><g transform="translate(-119 43)"><use href="#window"/></g>
<path d="M-5 42v100M-44 42v100M-84 42v100M-124 42v100" stroke-width="2"/>
</g>
<g transform="matrix(1 0.44523 0 1 146 6)"><path d="M0 0h60v139H0Z" fill="#2e241c"/><path d="M0 4h60v28H0Z" fill="#513e2c"/><path d="M0 32h60v10H0M0 39h60"/><g transform="translate(9 43)"><use href="#window"/></g></g></svg>''';

class _StoreCard extends StatelessWidget {
  const _StoreCard(
    this.name, {
    this.address,
    this.onTap,
    this.stats = const [],
  });
  final String name;
  final String? address;
  final VoidCallback? onTap;
  final List<(String, String)> stats;
  @override
  Widget build(BuildContext context) {
    final detail = address != null;
    final logo = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: detail ? 54 : 46,
        child: name.toLowerCase().replaceAll(' ', '').contains('kingclub')
            ? Image.asset('assets/legacy/aa/kingclub-store.png')
            : const ColoredBox(
                color: Colors.black54,
                child: Icon(Icons.storefront_outlined, color: _gold),
              ),
      ),
    );
    final title = Text(
      name,
      style: TextStyle(
        color: const Color(0xfffff4e2),
        fontWeight: FontWeight.bold,
        fontSize: detail ? 19 : 16,
      ),
    );
    return Material(
      color: const Color(0xff26221f),
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          foregroundDecoration: BoxDecoration(
            border: Border.all(color: const Color(0x28e6c99e)),
            borderRadius: BorderRadius.circular(19),
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff312c27), Color(0xff211d19)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: Align(
                  alignment: Alignment.topRight,
                  child: FractionallySizedBox(
                    widthFactor: detail ? 0.61 : 0.50,
                    child: ShaderMask(
                      blendMode: BlendMode.dstIn,
                      shaderCallback: (bounds) => const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xbbffffff),
                          Color(0x80ffffff),
                          Colors.transparent,
                        ],
                        stops: [0, .39, 1],
                      ).createShader(bounds),
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [Colors.transparent, Colors.white],
                          stops: [0, .55],
                        ).createShader(bounds),
                        child: SvgPicture.string(
                          _facade,
                          alignment: Alignment.topRight,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(17, 18, 17, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (detail) ...[
                      logo,
                      const SizedBox(height: 15),
                      title,
                      const Divider(height: 28, color: Color(0x29e6c99e)),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 17,
                            color: _gold,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              address!,
                              style: const TextStyle(
                                color: Color(0xffd8c8b5),
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          logo,
                          const SizedBox(width: 10),
                          Expanded(child: title),
                          if (onTap != null)
                            const Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: _gold,
                            ),
                        ],
                      ),
                      if (stats.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final (i, item) in stats.indexed)
                              Expanded(
                                child: Container(
                                  padding: EdgeInsets.only(
                                    left: i == 0 ? 0 : 12,
                                  ),
                                  decoration: BoxDecoration(
                                    border: i == 0
                                        ? null
                                        : const Border(
                                            left: BorderSide(
                                              color: Colors.white12,
                                            ),
                                          ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.$1,
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xffffe8c9),
                                        ),
                                      ),
                                      Text(
                                        item.$2,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: _gold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MerchantState extends State<_MerchantPage> {
  String get ref => widget.store['ref'] as String;
  String get name => widget.store['name'] as String;
  String t(String labels) => reservationText(context, labels);
  bool get limited => widget.store['activityOnly'] == true;
  int page = 0, filter = 0;
  late Future<Map<String, dynamic>> workspace = load();
  // 排期包含尚未生成分座记录的场次，按场次编号与分座工作台合并。
  Future<Map<String, dynamic>> load() async {
    Future<Map<String, dynamic>?> read(String action) async {
      try {
        return await callPartyAllocation({
          'action': action,
          'storeRef': ref,
          if (action == 'workspace') 'page': page,
        });
      } catch (_) {
        return null;
      }
    }

    final result = await Future.wait([
      read('workspace'),
      if (page == 0) read('friday'),
    ]);
    final seating = result.first;
    final schedule = page == 0 ? result.last : null;
    final items = {
      for (final row in reservationRows(seating?['items'])) row['ref']: row,
    };
    for (final slot in reservationRows(schedule?['slots'])) {
      final id = slot['partyRef'];
      items[id] = {
        ...?items[id],
        ...slot,
        'ref': id,
        'scheduled': true,
        'seating': items.containsKey(id),
      };
    }
    final rows = items.values.toList()
      ..sort((a, b) => '${a['startsAt']}'.compareTo('${b['startsAt']}'));
    return {
      'items': rows,
      'hasMore': seating?['hasMore'],
      'partial': seating == null || page == 0 && schedule == null,
    };
  }

  int status(Map<String, dynamic> row) {
    if (row['cancelStatus'] != null ||
        row['partyStatus'] == 'cancelled' ||
        row['partyStatus'] == 'ended' ||
        DateTime.tryParse('${row['endsAt']}')?.isBefore(DateTime.now()) ==
            true) {
      return 3;
    }
    if (reservationFlag(row['offerUnavailable']) ||
        reservationFlag(row['bookingUnavailable'])) {
      return 2;
    }
    if (DateTime.tryParse('${row['startsAt']}')?.isBefore(DateTime.now()) ==
        true) {
      return 4;
    }
    return 1;
  }

  List<String> get labels => [
    t('全部|All|全部|ทั้งหมด'),
    t('报名中|Open|報名中|เปิดจอง'),
    t('待开售|Pending|待開售|รอเปิด'),
    t('已结束|Ended|已結束|สิ้นสุด'),
    t('进行中|Live|進行中|กำลังจัด'),
  ];

  Widget eventCard(Map<String, dynamic> row) {
    final id = row['ref'] as String;
    final scheduled = row['scheduled'] == true;
    final state = status(row);
    final paid = row['paidCount'] as int;
    final capacity = row['capacity'] as int?;
    final theme = row['theme'] as String;
    final color = switch (state) {
      1 => const Color(0xff91d6b2),
      3 => Colors.white54,
      _ => _gold,
    };
    final action = state == 2 && scheduled
        ? t('设置开售|Set up|設定開售|ตั้งค่าการขาย')
        : state == 3
        ? t('查看详情|Details|查看詳情|รายละเอียด')
        : t('管理活动|Manage|管理活動|จัดการ');
    final day = reservationDate(row['startsAt']);
    final tag = row['cancelStatus'] != null || row['partyStatus'] == 'cancelled'
        ? t('已取消|Cancelled|已取消|ยกเลิก')
        : labels[state];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => open(
            scheduled
                ? FridaySchedulePage(
                    storeRef: ref,
                    storeName: name,
                    partyRef: id,
                    hasSeating: row['seating'] == true,
                  )
                : PartyAllocationDetailPage(storeRef: ref, partyRef: id),
          ),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox.square(
                        dimension: MediaQuery.sizeOf(context).width < 366
                            ? 58
                            : 72,
                        child: scheduled && theme.contains('卡颜')
                            ? Image.asset(
                                'assets/legacy/aa/friday-cover.png',
                                alignment: Alignment.topCenter,
                                fit: BoxFit.cover,
                              )
                            : ColoredBox(
                                color: const Color(0xff392f26),
                                child: Center(
                                  child: Text(
                                    day.length > 10
                                        ? day
                                              .substring(5, 10)
                                              .replaceFirst('-', '/')
                                        : day,
                                    style: const TextStyle(
                                      color: _gold,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            theme,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            day,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          if (row['tableRefs'] case final List tables)
                            Text(
                              tables.isEmpty
                                  ? t(
                                      '尚未选桌|No tables selected|尚未選桌|ยังไม่เลือกโต๊ะ',
                                    )
                                  : '${tables.length} ${t("桌|tables|桌|โต๊ะ")}',
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 12,
                              ),
                            )
                          else if (row['tableCount'] != null)
                            Text(
                              "${row['tableCount']} ${t('桌|tables|桌|โต๊ะ')}",
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .11),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(color: color, fontSize: 11),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24, color: Colors.white12),
                Row(
                  children: [
                    if (capacity != null && capacity > 0) ...[
                      Expanded(
                        child: LinearProgressIndicator(
                          value: (paid / capacity).clamp(0, 1),
                          color: _gold,
                          backgroundColor: Colors.white12,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      flex: 2,
                      fit: capacity == null ? FlexFit.tight : FlexFit.loose,
                      child: Text(
                        "${t('已报名|Joined|已報名|จองแล้ว')} $paid${capacity == null ? '' : ' / $capacity'}",
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white70,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xff39332d),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Text(
                        action,
                        style: const TextStyle(
                          color: _gold,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void refresh([int next = 0]) => setState(() {
    page = next;
    workspace = load();
  });
  Future<void> open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted && !limited) refresh();
  }

  String get more => t('更多管理|More tools|更多管理|เครื่องมือเพิ่มเติม');
  void settings({bool profile = false}) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => _StoreSettings(
        store: widget.store,
        call: widget.call,
        profile: profile,
      ),
    ),
  );
  Widget shortcut(
    IconData icon,
    String label,
    VoidCallback action, {
    bool primary = false,
  }) => Expanded(
    child: TextButton(
      onPressed: action,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
        foregroundColor: Colors.white,
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: primary ? _gold : _card,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 23, color: primary ? Colors.black : _gold),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(context, partnerText(context, 'merchant')),
      centerTitle: true,
      foregroundColor: Colors.white,
      actions: [
        if (!limited)
          IconButton(
            tooltip: more,
            onPressed: () => settings(),
            icon: const Icon(Icons.grid_view_outlined, color: _gold),
          ),
      ],
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: limited ? null : workspace,
      builder: (c, s) {
        final ready = s.connectionState == ConnectionState.done && s.hasData;
        final rows = ready
            ? reservationRows(s.data!['items'])
            : <Map<String, dynamic>>[];
        final paged = page > 0 || reservationFlag(s.data?['hasMore']);
        final partial = s.data?['partial'] == true;
        final filtered = rows.where((r) => filter == 0 || status(r) == filter);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
          children: [
            _StoreCard(
              name,
              onTap: limited ? null : () => settings(profile: true),
              stats: !ready || paged || partial
                  ? []
                  : [
                      (
                        '${rows.where((r) => status(r) == 1).length}',
                        labels[1],
                      ),
                      (
                        '${rows.where((r) => status(r) != 3).fold<int>(0, (n, r) => n + (r['paidCount'] as int))}',
                        t('已报名人数|Registered|已報名人數|ลงทะเบียนแล้ว'),
                      ),
                      (
                        '${rows.where((r) => status(r) == 2).length}',
                        labels[2],
                      ),
                    ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                shortcut(
                  Icons.edit_square,
                  t('发布活动|Publish|發布活動|เผยแพร่'),
                  () => open(PartyPublisherPage(storeRef: ref)),
                  primary: true,
                ),
                shortcut(
                  Icons.calendar_month_outlined,
                  t('周五排期|Fridays|週五排期|ตารางวันศุกร์'),
                  () =>
                      open(FridaySchedulePage(storeRef: ref, storeName: name)),
                ),
                if (!limited) ...[
                  shortcut(
                    Icons.event_seat_outlined,
                    t('活动分座|Seating|活動分座|จัดที่นั่ง'),
                    () => open(
                      PartyAllocationPage(
                        storeRef: ref,
                        onSchedule: () => open(
                          FridaySchedulePage(storeRef: ref, storeName: name),
                        ),
                      ),
                    ),
                  ),
                ],
                shortcut(
                  Icons.inventory_2_outlined,
                  t("套餐管理|Packages|套餐管理|จัดการแพ็กเกจ"),
                  () => MerchantKits(ref, name).manage(context),
                ),
                if (!limited)
                  shortcut(Icons.grid_view_rounded, more, () => settings()),
              ],
            ),
            if (!limited) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('活动管理|Activities|活動管理|จัดการกิจกรรม'),
                      style: const TextStyle(
                        fontSize: 19,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            AdmissionStaffPage(storeRef: ref, storeName: name),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_scanner, size: 17),
                    label: Text(admissionStaffTitle(c)),
                    style: TextButton.styleFrom(foregroundColor: _gold),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final i in [
                      0,
                      1,
                      2,
                      if (rows.any((r) => status(r) == 4) || filter == 4) 4,
                      3,
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 20),
                        child: InkWell(
                          onTap: () => setState(() => filter = i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  width: 2,
                                  color: filter == i
                                      ? _gold
                                      : Colors.transparent,
                                ),
                              ),
                            ),
                            child: Text(
                              labels[i],
                              style: TextStyle(
                                color: filter == i ? _gold : Colors.white60,
                                fontWeight: filter == i
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (s.hasError || partial)
                TextButton(
                  onPressed: () => refresh(page),
                  child: Text(
                    t(
                      '活动加载不完整，点击重试|Incomplete data · Retry|活動載入不完整，點擊重試|โหลดไม่ครบ แตะเพื่อลองใหม่',
                    ),
                  ),
                ),
              if (!ready && !s.hasError)
                const Center(child: CircularProgressIndicator())
              else if (filtered.isEmpty && !partial && !s.hasError)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      t('暂无符合条件的活动|No matching events|暫無符合條件的活動|ไม่พบกิจกรรม'),
                      style: const TextStyle(color: _gold),
                    ),
                  ),
                ),
              for (final row in filtered) eventCard(row),
              if (paged)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: page > 0 ? () => refresh(page - 1) : null,
                      child: Text(t('上一页|Previous|上一頁|ก่อนหน้า')),
                    ),
                    TextButton(
                      onPressed: reservationFlag(s.data?['hasMore'])
                          ? () => refresh(page + 1)
                          : null,
                      child: Text(t('下一页|Next|下一頁|ถัดไป')),
                    ),
                  ],
                ),
            ],
          ],
        );
      },
    ),
  );
}

class _StoreSettings extends StatefulWidget {
  const _StoreSettings({
    required this.store,
    required this.call,
    required this.profile,
  });
  final Map<String, dynamic> store;
  final PartnerCall call;
  final bool profile;
  @override
  State<_StoreSettings> createState() => _SettingsState();
}

class _SettingsState extends State<_StoreSettings> {
  Widget entry(IconData icon, String label, VoidCallback action) => ListTile(
    leading: Icon(icon, size: 20, color: _gold),
    title: Text(
      label,
      style: const TextStyle(color: Colors.white, fontSize: 15),
    ),
    trailing: const Icon(Icons.chevron_right, color: _gold, size: 18),
    onTap: action,
  );
  Widget group(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: _card,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: ListTile.divideTiles(
          context: context,
          tiles: children,
          color: Colors.white10,
        ).toList(),
      ),
    ),
  );
  late Future<Map<String, dynamic>> result = widget.call({
    'action': 'merchant',
    'storeRef': widget.store['ref'],
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111111),
    appBar: kingAppBar(
      context: context,
      title: _title(
        context,
        reservationText(
          context,
          widget.profile
              ? '门店资料|Store details|門市資料|ข้อมูลร้าน'
              : '更多管理|More tools|更多管理|เครื่องมือเพิ่มเติม',
        ),
      ),
      centerTitle: true,
      foregroundColor: Colors.white,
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
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
          children: [
            if (widget.profile) ...[
              _StoreCard(
                store['name'] as String,
                address: store['address']?.toString() ?? '—',
              ),
              group([
                entry(
                  Icons.grid_view_outlined,
                  reservationText(c, '门店管理|Store management|門市管理|จัดการร้าน'),
                  () => Navigator.push(
                    c,
                    MaterialPageRoute<void>(
                      builder: (_) => _StoreSettings(
                        store: widget.store,
                        call: widget.call,
                        profile: false,
                      ),
                    ),
                  ),
                ),
              ]),
            ] else ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  reservationText(
                    c,
                    '活动运营|Event operations|活動營運|จัดการกิจกรรม',
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              group([
                entry(
                  Icons.manage_accounts_outlined,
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
                      ),
                    ),
                  ),
                ),
                entry(
                  Icons.qr_code_scanner,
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
                if (store['currency'] == 'CNY') ...[
                  entry(
                    Icons.tune,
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

                  entry(
                    Icons.percent,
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
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 12),
                child: Text(
                  reservationText(c, '门店经营|Store operations|門市經營|จัดการร้าน'),
                  style: const TextStyle(
                    fontSize: 18,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              group([
                entry(
                  Icons.event_available_outlined,
                  reservationText(
                    c,
                    '预订产品|Reservation products|預訂產品|รายการจอง',
                  ),
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReservationProductsPage(
                        storeRef: widget.store['ref'] as String,
                      ),
                    ),
                  ),
                ),
                entry(
                  Icons.groups_outlined,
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
                entry(
                  Icons.assignment_outlined,
                  partnerText(c, 'monthlyTasks'),
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => MonthlyContractsPage(
                        storeRef: widget.store['ref'] as String,
                      ),
                    ),
                  ),
                ),
                entry(
                  Icons.inventory_2_outlined,
                  procurementText(c, [
                    '采购审批 / 清单',
                    'Procurement approval / list',
                    '採購審批 / 清單',
                    'อนุมัติ / รายการจัดซื้อ',
                  ]),
                  () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProcurementPage(
                        storeRef: widget.store['ref'] as String,
                      ),
                    ),
                  ),
                ),
                entry(
                  Icons.add_task,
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
              ]),
              Text(
                "${partnerText(c, 'currency')} · ${store['currency']}",
                style: const TextStyle(color: Colors.white54),
              ),
            ],
          ],
        );
      },
    ),
  );
}
