import 'package:kingclub/src/core/design_system/king_switch.dart';
import 'package:kingclub/src/core/design_system/king_control_sizes.dart';
import 'package:kingclub/src/core/formatters/money.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';

import '../../../core/design_system/king_theme.dart';

import '../../../core/media/cached_media_image.dart';
import '../../auth/domain/auth_repository.dart';
import '../data/together_party_draft.dart';
import '../data/together_rule_summary.dart';
import '../data/together_play.dart';
import '../data/together_store.dart';
import '../data/secure_together_publication.dart';
import 'reservation_components.dart' show reservationDate, reservationText;
import 'together_publish_confirmation_page.dart';
import 'together_store_picker_page.dart';
import 'legacy_club_components.dart';
import 'friday_schedule_page.dart';
import '../../../core/design_system/king_components.dart';

class TogetherPartyCreatePage extends StatefulWidget {
  const TogetherPartyCreatePage({
    super.key,
    required this.cityCode,
    required this.cityName,
    required this.onBack,
    this.loadLibrary,
    this.refreshLibrary,
    required this.uploadArtwork,
    this.onReview,
    this.publication,
    required this.stores,
    this.loadPackages,
    this.personal = false,
    this.onSelectCity,
    this.initialStore,
    this.initialTable,
    this.publisherType,
    this.contractRef,
    this.contractStartsAt,
    this.contractEndsAt,
    this.fridayStartsAt = const [],
  }) : assert(onReview != null || publication != null),
       assert(loadLibrary != null || publication != null);
  final String cityCode, cityName;
  final TogetherStore? initialStore;
  final TogetherTable? initialTable;
  final bool personal;
  final String? publisherType, contractRef;
  final DateTime? contractStartsAt, contractEndsAt;
  final List<DateTime> fridayStartsAt;
  final VoidCallback? onSelectCity;
  final TogetherStoreRepository stores;
  final Future<List<TogetherPackage>> Function(String storeRef)? loadPackages;
  final VoidCallback onBack;
  final Future<List<TogetherArtwork>> Function()? loadLibrary;
  final Future<List<TogetherArtwork>> Function()? refreshLibrary;
  final Future<TogetherArtwork?> Function() uploadArtwork;

  /// Opens the authoritative deposit quote/terms confirmation. Not publication.
  final Future<void> Function(TogetherPartyDraft)? onReview;
  final SecureTogetherPublication? publication;
  @override
  State<TogetherPartyCreatePage> createState() =>
      _TogetherPartyCreatePageState();
}

enum _Frequency { once, daily, friday }

class _TogetherPartyCreatePageState extends State<TogetherPartyCreatePage> {
  Future<List<TogetherPackage>> Function(String)? get _loadPackages =>
      widget.loadPackages ?? widget.publication?.packages;
  final _theme = TextEditingController(),
      _place = TextEditingController(),
      _description = TextEditingController(),
      _capacity = TextEditingController(text: '6'),
      _price = TextEditingController(),
      _total = TextEditingController();
  bool get _official => widget.publisherType == 'official';
  bool get _guided => widget.personal || widget.publisherType != null;
  final _welcome = TextEditingController();
  int _step = 0;
  String? _plan;
  bool _allowCoins = false;
  int? _minimumExperience;
  TogetherFeeMode _fee = TogetherFeeMode.aa;
  bool _genderRatio = false;
  bool _allowOverage = false;
  bool get _usesOverage => _allowOverage && _fee != TogetherFeeMode.hostTreat;
  final _maleScore = TextEditingController(),
      _femaleScore = TextEditingController();
  final Set<String> _excludedSigns = {};
  final Set<String> _excludedAnimals = {};
  final _minimumAge = TextEditingController(),
      _maximumAge = TextEditingController(),
      _overagePrice = TextEditingController(text: '10');
  final _maleSeats = TextEditingController(text: '3'),
      _femaleSeats = TextEditingController(text: '3');
  bool get _usesGenderPricing => _genderRatio || _fee == TogetherFeeMode.menPay;
  DateTime? _start, _end, _fridayStart;
  int _dailyCount = 1;
  int? _autoSeatHours;
  bool get _daily => _dailyCount > 1;
  DateTime? get _activeStart => _fridayStart ?? _start;
  DateTime? get _activeEnd =>
      _fridayStart?.add(TogetherPartySchedule.fridayDuration) ?? _end;
  TogetherPartySchedule get _schedule => TogetherPartySchedule(
    contractStartsAt: widget.contractStartsAt,
    contractEndsAt: widget.contractEndsAt,
  );
  TogetherArtwork? _background;
  List<TogetherArtwork>? _refreshedLibrary;
  final List<TogetherArtwork> _posters = [];
  TogetherArtwork? get _poster => _posters.firstOrNull;
  bool _busy = false;
  String? _error;
  TogetherStore? _store;
  TogetherPackage? _package;
  TogetherTable? _table;
  final List<TogetherTable> _tablePool = [];
  int get _tableCapacity => _official
      ? _tablePool.fold<int>(0, (sum, v) => sum + v.maximumSeats)
      : (_table?.maximumSeats ?? 0);
  int get _packageCount => _official ? _tablePool.length : 1;
  void _updatePackageTotal() {
    if (_package != null) {
      _total.text = (_package!.baseTotalMinor * _packageCount / 100)
          .toStringAsFixed(2);
    }
  }

  @override
  void initState() {
    super.initState();
    _store = widget.initialStore;
    _table = widget.initialTable;
    if (_official && _table != null) _tablePool.add(_table!);
    if (widget.contractStartsAt != null) {
      final range = _startRange();
      if (range != null) {
        final preferred = _minute(DateTime.now()).add(const Duration(hours: 1));
        _setStart(
          preferred.isBefore(range.start) || preferred.isAfter(range.end)
              ? range.start
              : preferred,
        );
      }
    }
    if (_store != null) _place.text = _store!.address;
    if (_table != null) _capacity.text = '${_table!.maximumSeats.clamp(2, 6)}';
  }

  @override
  void didUpdateWidget(covariant TogetherPartyCreatePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cityCode != widget.cityCode ||
        oldWidget.stores != widget.stores) {
      _refreshedLibrary = null;
      _fridayStart = null;
      _dailyCount = 1;
      _autoSeatHours = null;
      _store = null;
      _package = null;
      _table = null;
      _tablePool.clear();
      _place.clear();
      _total.clear();
      _step = 0;
    }
  }

  Future<void> _pickVenue({bool table = false}) async {
    if (_busy ||
        (table && _store == null) ||
        (widget.publisherType != null && !table) ||
        (table && widget.contractRef != null)) {
      return;
    }
    if (_guided && !table) {
      final city = widget.cityCode;
      final selected = await TogetherStorePickerPage.open(
        context,
        repository: widget.stores,
        cityCode: city,
        cityName: widget.cityName,
      );
      if (!mounted ||
          city != widget.cityCode ||
          selected == null ||
          selected.ref == _store?.ref) {
        return;
      }
      setState(() {
        _store = selected;
        _table = null;
        _tablePool.clear();
        _package = null;
        _total.clear();
        _place.text = selected.address;
        _error = null;
      });
      return;
    }
    final city = widget.cityCode;
    final repository = widget.stores;
    final store = _store;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final entries = table
          ? (await repository.tables(storeRef: store!.ref))
                .where((v) => v.storeRef == store.ref && v.maximumSeats >= 2)
                .toList()
          : (await repository.list(cityCode: city))
                .where((v) => v.cityCode == city && v.ref.isNotEmpty)
                .toList();
      if (!mounted || city != widget.cityCode || repository != widget.stores) {
        return;
      }
      if (table && _official) {
        final selected = <String>{for (final v in _tablePool) v.ref};
        final tables = entries.cast<TogetherTable>();
        final result = await showModalBottomSheet<List<TogetherTable>>(
          context: context,
          backgroundColor: const Color(0xff202020),
          isScrollControlled: true,
          showDragHandle: true,
          builder: (sheet) => StatefulBuilder(
            builder: (sheet, update) => SafeArea(
              child: SizedBox(
                height: MediaQuery.sizeOf(sheet).height * .65,
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        '预留位置 · 可多选',
                        style: TextStyle(color: Colors.white, fontSize: 17),
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        children: [
                          if (tables.isNotEmpty && tables.length <= 30)
                            CheckboxListTile(
                              value: selected.length == tables.length,
                              title: const Text(
                                '全场活动 · 选择全部卡座／包厢',
                                style: TextStyle(color: Colors.white),
                              ),
                              subtitle: const Text(
                                '也可取消全选，逐一选择部分位置',
                                style: TextStyle(color: Colors.white60),
                              ),
                              onChanged: (checked) => update(() {
                                selected.clear();
                                if (checked == true) {
                                  selected.addAll(tables.map((t) => t.ref));
                                }
                              }),
                            ),
                          if (tables.isEmpty)
                            const ListTile(title: Text('该门店暂无可用桌台')),
                          for (final v in tables)
                            CheckboxListTile(
                              value: selected.contains(v.ref),
                              activeColor: legacyGold,
                              title: Text(
                                v.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                ),
                              ),
                              subtitle: Text(
                                '最多 ${v.maximumSeats} 人',
                                style: const TextStyle(color: Colors.white60),
                              ),
                              onChanged: (checked) => update(() {
                                if (checked == true && selected.length < 30) {
                                  selected.add(v.ref);
                                }
                                if (checked != true) selected.remove(v.ref);
                              }),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton(
                          key: const ValueKey('pool-confirm'),
                          style: FilledButton.styleFrom(
                            backgroundColor: legacyGold,
                            foregroundColor: Colors.black,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: selected.isEmpty
                              ? null
                              : () => Navigator.pop(
                                  sheet,
                                  tables
                                      .where((v) => selected.contains(v.ref))
                                      .toList(),
                                ),
                          child: Text('确定 · ${selected.length} 桌'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        if (!mounted || _store != store || result == null) return;
        setState(() {
          _tablePool
            ..clear()
            ..addAll(result);
          _table = result.first;
          _capacity.text =
              '${(int.tryParse(_capacity.text) ?? 2).clamp(2, _tableCapacity)}';
          _updatePackageTotal();
        });
        return;
      }
      final selected = await showModalBottomSheet<Object>(
        context: context,
        backgroundColor: const Color(0xFF191919),
        showDragHandle: true,
        builder: (sheetContext) => SafeArea(
          child: entries.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    table ? '该门店暂无可用桌台' : '当前城市暂无可选门店',
                    style: const TextStyle(color: Colors.white70),
                  ),
                )
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: entries.length,
                  itemBuilder: (_, index) {
                    final entry = entries[index];
                    final title = entry is TogetherStore
                        ? entry.name
                        : (entry as TogetherTable).name;
                    final subtitle = entry is TogetherStore
                        ? entry.address
                        : '最多 ${(entry as TogetherTable).maximumSeats} 人';
                    return ListTile(
                      title: Text(
                        title,
                        style: const TextStyle(color: legacyGold),
                      ),
                      subtitle: Text(
                        subtitle,
                        style: const TextStyle(color: Colors.white54),
                      ),
                      onTap: () => Navigator.pop(sheetContext, entry),
                    );
                  },
                ),
        ),
      );
      if (!mounted || city != widget.cityCode || repository != widget.stores) {
        return;
      }
      setState(() {
        if (selected is TogetherStore) {
          _store = selected;
          _package = null;
          _table = null;
          _tablePool.clear();
          _place.text = selected.address;
        } else if (selected is TogetherTable &&
            selected.storeRef == _store?.ref) {
          _table = selected;
          if (_guided) {
            final count = int.tryParse(_capacity.text) ?? 2;
            _capacity.text = '${count.clamp(2, selected.maximumSeats)}';
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法读取门店或桌台，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _welcome.dispose();
    for (final controller in [
      _theme,
      _place,
      _description,
      _capacity,
      _price,
      _total,
      _maleSeats,
      _femaleSeats,
      _minimumAge,
      _maximumAge,
      _overagePrice,
      _maleScore,
      _femaleScore,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  DateTime _minute(DateTime d) =>
      DateTime(d.year, d.month, d.day, d.hour, d.minute);

  DateTimeRange? _startRange() {
    final now = DateTime.now();
    var first = _minute(now).add(const Duration(minutes: 1));
    final contract = widget.contractStartsAt?.toLocal();
    if (contract != null && contract.isAfter(first)) {
      first = _minute(contract);
      if (first.isBefore(contract)) {
        first = first.add(const Duration(minutes: 1));
      }
    }
    final end = widget.contractEndsAt?.toLocal();
    final last = end == null
        ? DateTime(now.year + 1, now.month, now.day, 23, 59)
        : _minute(end).subtract(const Duration(minutes: 1));
    return first.isAfter(last) ? null : DateTimeRange(start: first, end: last);
  }

  void _setStart(DateTime start) {
    _start = start;
    final last = _minute(_schedule.latestEnd(start));
    if (_end == null || !_end!.isAfter(start) || _end!.isAfter(last)) {
      final preferred = start.add(const Duration(hours: 3));
      _end = preferred.isAfter(last) ? last : preferred;
    }
  }

  Future<void> _pickTime(bool start) async {
    final range = _startRange();
    if (range == null) {
      setState(() => _error = '签约期内已没有可选时段');
      return;
    }
    if (!start && (_start == null || _start!.isBefore(range.start))) {
      setState(() => _error = '请先选择有效的活动开始时间');
      return;
    }
    final first = start ? range.start : _start!.add(const Duration(minutes: 1));
    final last = start ? range.end : _minute(_schedule.latestEnd(_start!));
    final current = (start ? _start : _end) ?? first;
    final initial = current.isBefore(first)
        ? first
        : current.isAfter(last)
        ? last
        : current;
    final date = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDate: initial,
    );
    if (date == null || !mounted) return;
    final min = DateUtils.isSameDay(date, first) ? first : date;
    final max = DateUtils.isSameDay(date, last)
        ? last
        : DateTime(date.year, date.month, date.day, 23, 59);
    var selected = DateTime(
      date.year,
      date.month,
      date.day,
      initial.hour,
      initial.minute,
    );
    if (selected.isBefore(min)) selected = min;
    if (selected.isAfter(max)) selected = max;
    final value = await showModalBottomSheet<DateTime>(
      context: context,
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: 270,
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(sheet),
                    child: const Text('取消'),
                  ),
                  Flexible(
                    child: Text(
                      '${start ? '开始' : '结束'} · ${reservationDate(date).split(' ').first}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheet, selected),
                    child: const Text('确定'),
                  ),
                ],
              ),
              Expanded(
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: true,
                  initialDateTime: selected,
                  minimumDate: min,
                  maximumDate: max,
                  onDateTimeChanged: (time) => selected = time,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (value == null || !mounted) return;
    setState(() {
      _error = null;
      if (start) {
        _setStart(value);
      } else {
        _end = value;
      }
    });
  }

  Future<void> _pickArtwork(
    bool poster, {
    bool upload = false,
    bool refresh = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      TogetherArtwork? selected;
      if (upload) {
        selected = await widget.uploadArtwork();
        if (!mounted) return;
      }
      if (!upload || widget.refreshLibrary != null) {
        if (upload || refresh) {
          _refreshedLibrary = await widget.refreshLibrary!();
        }
        final items =
            _refreshedLibrary ??
            await (widget.loadLibrary ?? widget.publication!.artwork)();
        final library = items
            .where((a) => a.status == TogetherArtworkStatus.approved)
            .toList();
        if (!mounted) return;
        selected = await showModalBottomSheet<TogetherArtwork>(
          context: context,
          backgroundColor: const Color(0xFF191919),
          showDragHandle: true,
          builder: (context) => SafeArea(
            child: library.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(30),
                    child: Text(
                      '暂无已审核通过的素材',
                      style: TextStyle(color: Colors.white70),
                    ),
                  )
                : GridView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                        ),
                    itemCount: library.length,
                    itemBuilder: (_, i) => InkWell(
                      onTap: () => Navigator.pop(context, library[i]),
                      child: Column(
                        children: [
                          Expanded(child: CachedMediaImage(library[i].url)),
                          Text(
                            library[i].name,
                            style: const TextStyle(color: legacyGold),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      }
      if (!mounted || selected == null) return;
      setState(() {
        if (poster) {
          if (_posters.any((p) => p.ref == selected!.ref)) {
            _error = '这张海报已选择';
          } else if (_posters.length < 3) {
            _posters.add(selected!);
          }
        } else {
          _background = selected;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法读取素材，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickPackage() async {
    final store = _store;
    if (store == null || _loadPackages == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final packages = await _loadPackages!(store.ref);
      if (!mounted || _store != store) return;
      final selected = await showModalBottomSheet<TogetherPackage>(
        context: context,
        backgroundColor: const Color(0xFF191919),
        builder: (sheet) => SafeArea(
          child: packages.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('该门店暂无组局套餐', style: TextStyle(color: legacyGold)),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final p in packages.where(
                      (p) => p.storeRef == store.ref,
                    ))
                      ListTile(
                        title: Text(
                          p.name,
                          style: const TextStyle(color: legacyGold),
                        ),
                        subtitle: Text(
                          '¥${moneyAmount((p.baseTotalMinor / 100))}',
                          style: const TextStyle(color: Colors.white70),
                        ),
                        onTap: () => Navigator.pop(sheet, p),
                      ),
                  ],
                ),
        ),
      );
      if (!mounted || _store != store || selected == null) return;
      setState(() {
        _package = selected;
        if (widget.publication?.memberLevels.containsKey(_minimumExperience) !=
            true) {
          _minimumExperience = null;
        }
        _updatePackageTotal();
      });
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法读取套餐，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _review() async {
    if (_busy) return;
    if (_store == null) {
      setState(() => _error = '请先选择活动门店');
      return;
    }
    if (_guided && _table == null) {
      setState(() => _error = '请先选择卡座');
      return;
    }
    final count = int.tryParse(_capacity.text.trim());
    final price =
        _fee == TogetherFeeMode.hostTreat || _fee == TogetherFeeMode.menPay
        ? 0
        : TogetherPartyDraft.parseMoney(_price.text);
    final total = TogetherPartyDraft.parseMoney(_total.text);
    if (_loadPackages != null && _package == null) {
      setState(() => _error = '请选择门店组局套餐');
      return;
    }
    if (count == null ||
        price == null ||
        total == null ||
        _activeStart == null ||
        _activeEnd == null ||
        _background == null ||
        _poster == null) {
      setState(() => _error = '请完整填写时间、人数、费用，并选择背景和海报');
      return;
    }
    final minimumAge = int.tryParse(_minimumAge.text.trim());
    final maximumAge = int.tryParse(_maximumAge.text.trim());
    final overagePrice = TogetherPartyDraft.parseMoney(_overagePrice.text);
    if ((_minimumAge.text.isNotEmpty &&
            (minimumAge == null || minimumAge < 18 || minimumAge > 120)) ||
        (_maximumAge.text.isNotEmpty &&
            (maximumAge == null || maximumAge < 18 || maximumAge > 120)) ||
        (minimumAge != null && maximumAge != null && minimumAge > maximumAge) ||
        (_usesOverage && (maximumAge == null || overagePrice == null))) {
      setState(() => _error = '请检查年龄范围；超龄加价需要设置年龄上限和每岁金额');
      return;
    }
    final maleScore = double.tryParse(_maleScore.text.trim());
    final femaleScore = double.tryParse(_femaleScore.text.trim());
    if ((_maleScore.text.trim().isNotEmpty &&
            (maleScore == null ||
                !maleScore.isFinite ||
                maleScore < 0 ||
                maleScore > 100)) ||
        (_femaleScore.text.trim().isNotEmpty &&
            (femaleScore == null ||
                !femaleScore.isFinite ||
                femaleScore < 0 ||
                femaleScore > 100))) {
      setState(() => _error = '男女颜值评分须为0至100分，不限制可留空');
      return;
    }
    final draft = TogetherPartyDraft(
      official: _official,
      weeklyFriday: _fridayStart != null,
      dailyCount: _dailyCount,
      autoSeatHours: _autoSeatHours,
      contractRef: widget.contractRef,
      schedule: _schedule,
      allowCoins: _fee != TogetherFeeMode.hostTreat && _allowCoins,
      theme: _theme.text.trim(),
      cityCode: widget.cityCode,
      store: _store!,
      place: _place.text.trim(),
      startsAt: _activeStart!,
      endsAt: _activeEnd!,
      capacity: count,
      feeMode: _fee,
      priceMinor: price,
      totalCostMinor: total,
      description: [
        if (_guided) _welcome.text.trim(),
        _description.text.trim(),
      ].where((text) => text.isNotEmpty).join('\n\n'),
      background: _background!,
      poster: _poster!,
      additionalPosters: _posters.skip(1).toList(),
      table: _table,
      tablePool: List.unmodifiable(_tablePool),
      package: _package,
      eligibilityRules: {
        'minAge': ?minimumAge,
        'maxAge': ?maximumAge,
        'minimumMaleScore': ?maleScore,
        'minimumExperience': ?_minimumExperience,
        'minimumFemaleScore': ?femaleScore,
        if (_excludedSigns.isNotEmpty)
          'excludedStarSigns': _excludedSigns.toList(),
        if (_excludedAnimals.isNotEmpty)
          'excludedChineseZodiacs': _excludedAnimals.toList(),
        if (_usesOverage) 'overageCentsPerYear': '$overagePrice',
      },
      maleSeats: _usesGenderPricing
          ? int.tryParse(_maleSeats.text.trim())
          : null,
      femaleSeats: _usesGenderPricing
          ? int.tryParse(_femaleSeats.text.trim())
          : null,
      femaleBasePriceMinor: _usesGenderPricing ? price : null,
    );
    final error = draft.validate(now: DateTime.now());
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final publication = widget.publication;
      if (publication != null) {
        final partyRef = await Navigator.of(context).push<String>(
          MaterialPageRoute(
            builder: (_) => TogetherPublishConfirmationPage(
              draft: draft,
              publication: publication,
            ),
          ),
        );
        if (mounted && partyRef != null) Navigator.of(context).pop(partyRef);
      } else {
        await widget.onReview!(draft);
      }
    } on AuthFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } catch (_) {
      if (mounted) setState(() => _error = '暂时无法获取确认信息，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool number = false,
    int lines = 1,
    bool compact = false,
  }) => Padding(
    padding: EdgeInsets.only(bottom: compact ? 8 : 16),
    child: TextField(
      controller: controller,
      maxLines: lines,
      style: const TextStyle(color: Colors.white),
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      decoration: InputDecoration(
        contentPadding: compact ? const EdgeInsets.all(12) : null,
        labelText: label,
        labelStyle: const TextStyle(color: legacyGold),
        filled: true,
        fillColor: const Color(0xFF202020),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
  Widget _artwork(bool poster) {
    final asset = poster ? _poster : _background;
    final title = poster ? '活动海报' : '卡片背景';
    final disabled = _busy || (poster && _posters.length == 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: legacyGold)),
        if (poster && _posters.isNotEmpty)
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < _posters.length; i++)
                InputChip(
                  label: Text('海报${i + 1} · ${_posters[i].name}'),
                  onDeleted: _busy
                      ? null
                      : () => setState(() => _posters.removeAt(i)),
                ),
            ],
          ),
        if (asset != null) ...[
          const SizedBox(height: 8),
          SizedBox(height: 90, child: CachedMediaImage(asset.url)),
          Text(switch (asset.status) {
            TogetherArtworkStatus.approved => '审核通过',
            TogetherArtworkStatus.pending => '审核中，通过后可发布',
            TogetherArtworkStatus.rejected =>
              asset.rejectionReason ?? '审核未通过，请重新选择',
          }, style: const TextStyle(color: Colors.white54)),
        ],
        Wrap(
          children: [
            TextButton(
              onPressed: disabled ? null : () => _pickArtwork(poster),
              child: Text(widget.refreshLibrary == null ? '样例库' : '素材库'),
            ),
            TextButton(
              onPressed: disabled
                  ? null
                  : () => _pickArtwork(poster, upload: true),
              child: const Text('自行上传'),
            ),
            if (widget.refreshLibrary != null)
              TextButton(
                onPressed: disabled
                    ? null
                    : () => _pickArtwork(poster, refresh: true),
                child: const Text('刷新素材'),
              ),
          ],
        ),
      ],
    );
  }

  Widget _group(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: const BoxDecoration(
      color: Color(0xFF11100D),
      border: Border.symmetric(
        horizontal: BorderSide(color: Color(0x22C9B69E)),
      ),
    ),
    child: Column(children: children),
  );

  Widget _selection(
    String label,
    String value,
    VoidCallback? action, {
    bool accent = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 6),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: legacyGold, fontSize: 16),
            ),
          ),
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : action,
                style: TextButton.styleFrom(
                  backgroundColor: action == null || accent
                      ? Colors.transparent
                      : const Color(0x15C9B69E),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          color: accent ? const Color(0xFFFCA800) : legacyGold,
                          fontSize: 16,
                          fontWeight: accent
                              ? FontWeight.w400
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                    if (action != null && !accent) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.keyboard_arrow_down,
                        size: 16,
                        color: legacyGold,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _toggle(
    String title,
    String hint,
    bool value,
    ValueChanged<bool> change,
  ) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: title,
                  style: const TextStyle(color: legacyGold, fontSize: 16),
                ),
                TextSpan(
                  text: '（$hint）',
                  style: const TextStyle(
                    color: Color(0xFF77716A),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        KingSwitch(
          value: value,
          onChanged: _busy ? null : (v) => setState(() => change(v)),
        ),
      ],
    ),
  );

  Future<void> _wheel(
    String title,
    List<List<String>> columns,
    List<int> initial,
    void Function(List<int>) apply,
  ) async {
    final chosen = [...initial];
    final controllers = [
      for (final i in initial) FixedExtentScrollController(initialItem: i),
    ];
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF191714),
      builder: (sheet) => SafeArea(
        child: SizedBox(
          height: 310,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text(
                  title,
                  style: const TextStyle(color: legacyGold, fontSize: 18),
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    for (var c = 0; c < columns.length; c++)
                      Expanded(
                        child: CupertinoPicker(
                          scrollController: controllers[c],
                          itemExtent: 42,
                          onSelectedItemChanged: (i) => chosen[c] = i,
                          children: [
                            for (final value in columns[c])
                              Center(
                                child: Text(
                                  value,
                                  style: const TextStyle(
                                    color: legacyGold,
                                    fontSize: 20,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(sheet, false),
                    child: const Text('取消'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheet, true),
                    child: const Text('确定'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    for (final controller in controllers) {
      controller.dispose();
    }
    if (result == true && mounted) setState(() => apply(chosen));
  }

  Future<void> _pickLimits(bool age) async {
    final left = age ? _minimumAge : _maleScore;
    final right = age ? _maximumAge : _femaleScore;
    final values = [
      '',
      for (var i = age ? 18 : 0; i <= (age ? 120 : 100); i++) '$i',
    ];
    await _wheel(
      age ? '年龄范围 · 按活动当天周岁' : 'AI卡颜 · 男 / 女最低分',
      [
        for (var c = 0; c < 2; c++)
          [for (final v in values) v.isEmpty ? '不限制' : '$v${age ? '岁' : '分'}'],
      ],
      [
        values.indexOf(left.text).clamp(0, values.length - 1),
        values.indexOf(right.text).clamp(0, values.length - 1),
      ],
      (indexes) {
        left.text = values[indexes[0]];
        right.text = values[indexes[1]];
      },
    );
  }

  String _limitText(bool age) {
    final a = age ? _minimumAge.text : _maleScore.text;
    final b = age ? _maximumAge.text : _femaleScore.text;
    if (a.isEmpty && b.isEmpty) return '不限制';
    return age
        ? '${a.isEmpty ? '不限' : a} — ${b.isEmpty ? '不限' : b} 岁'
        : '男 ${a.isEmpty ? '不限' : a} / 女 ${b.isEmpty ? '不限' : b}';
  }

  Widget _exclusions(List<String> values, String labels, Set<String> selected) {
    final names = reservationText(
      context,
      '${values.join(' ')}|$labels',
    ).split(' ');
    return Wrap(
      spacing: 8,
      children: [
        for (final (i, value) in values.indexed)
          FilterChip(
            label: Text(names[i]),
            selected: selected.contains(value),
            onSelected: _busy
                ? null
                : (checked) => setState(() {
                    if (checked) {
                      selected.add(value);
                    } else {
                      selected.remove(value);
                    }
                  }),
          ),
      ],
    );
  }

  Widget _moreRules() {
    String tr(String labels) => reservationText(context, labels);
    final levels = widget.publication?.memberLevels;
    final enabled =
        _usesOverage ||
        _minimumExperience != null ||
        _excludedSigns.isNotEmpty ||
        _excludedAnimals.isNotEmpty;
    const gold = TextStyle(color: legacyGold);
    final padding = _guided ? 28.0 : 0.0;
    return ExpansionTile(
      title: Text(
        tr('更多参加条件|More requirements|更多參加條件|เงื่อนไขเพิ่มเติม'),
        style: gold,
      ),
      subtitle: Text(
        enabled
            ? tr(
                '已设置，展开修改|Configured · Tap to edit|已設定，展開修改|ตั้งค่าแล้ว แตะเพื่อแก้ไข',
              )
            : tr(
                '可选，不设置则不限制|Optional · No restrictions by default|可選，不設定則不限制|ไม่บังคับ หากไม่ตั้งค่าจะไม่มีข้อจำกัด',
              ),
        style: const TextStyle(color: Colors.white54),
      ),
      iconColor: legacyGold,
      collapsedIconColor: legacyGold,
      tilePadding: EdgeInsets.symmetric(horizontal: padding),
      childrenPadding: EdgeInsets.fromLTRB(padding, 0, padding, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_guided) ...[
          _field('男士最低颜值评分（0—100）', _maleScore, number: true),
          _field('女士最低颜值评分（0—100）', _femaleScore, number: true),
        ],
        if (_fee != TogetherFeeMode.hostTreat) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    '允许超龄加价参加|Allow older guests for a surcharge|允許超齡加價參加|อนุญาตให้ผู้ที่อายุเกินจ่ายเพิ่มเพื่อเข้าร่วม',
                  ),
                  style: gold,
                ),
              ),
              KingSwitch(
                value: _allowOverage,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _allowOverage = v),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_allowOverage)
            _field(
              tr(
                '每超一岁加收（元）|Extra per year (¥)|每超一歲加收（元）|ค่าบริการเพิ่มต่อปี (หยวน)',
              ),
              _overagePrice,
              number: true,
            ),
        ],
        if (levels != null && levels.isNotEmpty) ...[
          DropdownButtonFormField<int>(
            initialValue: _minimumExperience ?? -1,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: tr(
                '最低会员等级|Minimum membership level|最低會員等級|ระดับสมาชิกขั้นต่ำ',
              ),
              labelStyle: gold,
            ),
            dropdownColor: const Color(0xFF191919),
            style: gold,
            items: [
              DropdownMenuItem(
                value: -1,
                child: Text(tr('不限等级|Any level|不限等級|ทุกระดับ')),
              ),
              for (final level in levels.entries)
                DropdownMenuItem(
                  value: level.key,
                  child: Text(level.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _busy
                ? null
                : (v) =>
                      setState(() => _minimumExperience = v == -1 ? null : v),
          ),
          const SizedBox(height: 16),
        ],
        Text(
          tr(
            '不接受的属相（按农历春节划分，可多选）|Exclude Chinese zodiac signs (Lunar New Year)|不接受的屬相（按農曆春節劃分，可多選）|นักษัตรที่ไม่รับ โดยยึดวันตรุษจีน',
          ),
          style: gold,
        ),
        _exclusions(
          togetherChineseZodiacs,
          'Rat Ox Tiger Rabbit Dragon Snake Horse Goat Monkey Rooster Dog Pig|鼠 牛 虎 兔 龍 蛇 馬 羊 猴 雞 狗 豬|ชวด ฉลู ขาล เถาะ มะโรง มะเส็ง มะเมีย มะแม วอก ระกา จอ กุน',
          _excludedAnimals,
        ),
        const SizedBox(height: 12),
        Text(
          tr('不接受的星座（可多选）|Exclude star signs|不接受的星座（可多選）|ราศีที่ไม่รับ'),
          style: gold,
        ),
        _exclusions(
          togetherStarSigns,
          'Aries Taurus Gemini Cancer Leo Virgo Libra Scorpio Sagittarius Capricorn Aquarius Pisces|白羊座 金牛座 雙子座 巨蟹座 獅子座 處女座 天秤座 天蠍座 射手座 摩羯座 水瓶座 雙魚座|เมษ พฤษภ เมถุน กรกฎ สิงห์ กันย์ ตุล พิจิก ธนู มังกร กุมภ์ มีน',
          _excludedSigns,
        ),
      ],
    );
  }

  List<String> get _steps => widget.publisherType != null
      ? [
          reservationText(context, '选择活动排期|Schedule|選擇活動排期|กำหนดการ'),
          reservationText(
            context,
            '主题与活动方案|Event details|主題與活動方案|รายละเอียดกิจกรรม',
          ),
          reservationText(
            context,
            '位置、时间与套餐|Tables, time and package|位置、時間與套餐|โต๊ะ เวลา และแพ็กเกจ',
          ),
          reservationText(
            context,
            '设置参加规则|Entry rules|設置參加規則|เงื่อนไขเข้าร่วม',
          ),
          reservationText(
            context,
            '完善活动介绍|Description and artwork|完善活動介紹|รายละเอียดและรูปภาพ',
          ),
        ]
      : ['选择城市与门店', '主题与组局方案', '预订卡座与套餐', '设置参加规则', '完善活动介绍'];

  void _previous() {
    if (_step == 0) {
      widget.onBack();
      return;
    }
    setState(() {
      _step--;
      _error = null;
    });
  }

  void _next() {
    String? error;
    if (_step == 0) {
      if (_store == null) {
        error = '请选择允许组局的商家';
      }
    } else if (_step == 1) {
      if (_plan == null) {
        error = '请选择组局方案或自定义';
      } else if (_theme.text.trim().isEmpty) {
        error = '请输入活动主题';
      } else if (_theme.text.trim().length > 30) {
        error = '活动主题请控制在30字以内';
      } else if (_welcome.text.trim().isEmpty) {
        error = '请输入欢迎语';
      } else if (_welcome.text.trim().length > 500) {
        error = '欢迎语请控制在500字以内';
      }
    } else if (_step == 2) {
      error = _schedule.validate(_activeStart, _activeEnd, DateTime.now());
      if (_table == null) error ??= '请选择卡座';
      if (_package == null) error ??= '请选择活动套餐';
    } else if (_step == 3) {
      final count = int.tryParse(_capacity.text);
      final male = int.tryParse(_maleSeats.text);
      final female = int.tryParse(_femaleSeats.text);
      final price = TogetherPartyDraft.parseMoney(_price.text);
      final minAge = int.tryParse(_minimumAge.text);
      final maxAge = int.tryParse(_maximumAge.text);
      if (_fee == TogetherFeeMode.aa && price == null) {
        error = '请输入精确到分的每人金额';
      } else if (_usesGenderPricing &&
          (male == null ||
              female == null ||
              male < 0 ||
              female < 0 ||
              male + female != count)) {
        error = '男女人数不能为负，合计必须等于总人数';
      } else if (_usesGenderPricing &&
          _fee != TogetherFeeMode.hostTreat &&
          male == 0) {
        error = '男士至少1人';
      } else if (minAge != null && maxAge != null && minAge > maxAge) {
        error = '年龄下限不能超过上限';
      } else if (_usesOverage) {
        final extra = TogetherPartyDraft.parseMoney(_overagePrice.text);
        if (maxAge == null) {
          error = reservationText(
            context,
            '超龄加价需要设置年龄上限|Set a maximum age for the surcharge|超齡加價需要設定年齡上限|กรุณากำหนดอายุสูงสุดก่อนคิดค่าบริการเพิ่ม',
          );
        } else if (extra == null || extra > 99999999) {
          error = reservationText(
            context,
            '每岁加价请填写 0 至 999999.99 元|Enter a surcharge of ¥0 to ¥999999.99 per year|每歲加價請填寫 0 至 999999.99 元|กรอกค่าบริการเพิ่มปีละ 0 ถึง 999999.99 หยวน',
          );
        }
      }
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    if (_step == 4) {
      _review();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _step++;
      _error = null;
    });
  }

  bool get _compactWizard =>
      MediaQuery.sizeOf(context).height -
          MediaQuery.paddingOf(context).vertical <
      620;

  Widget _planOption(String title, String description, TogetherFeeMode mode) =>
      Material(
        color: _plan == title
            ? const Color(0xFF302A22)
            : const Color(0xFF191816),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() {
            _plan = title;
            _fee = mode;
            if (mode != TogetherFeeMode.aa) _fridayStart = null;
            if (mode == TogetherFeeMode.hostTreat) _dailyCount = 1;
            _error = null;
          }),
          child: Padding(
            padding: EdgeInsets.all(_compactWizard ? 8 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          color: legacyGold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      _plan == title
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: _plan == title ? legacyGold : Colors.white38,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _centeredChoice(String label, String value, VoidCallback? onTap) =>
      InkWell(
        onTap: onTap,
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            child: Column(
              children: [
                Text(
                  label,
                  style: const TextStyle(color: Colors.white54, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  value,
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
      );

  String _timeText(DateTime? time) {
    if (time != null) return reservationDate(time);
    return _daily
        ? reservationText(
            context,
            '选择日期时间|Select date and time|選擇日期時間|เลือกวันและเวลา',
          )
        : '选择日期时间';
  }

  void _selectFrequency(_Frequency mode) {
    final first = widget.fridayStartsAt
        .where((date) => date.isAfter(DateTime.now()))
        .firstOrNull;
    setState(() {
      _fridayStart = mode == _Frequency.friday ? first : null;
      _dailyCount = mode == _Frequency.daily ? 2 : 1;
      if (mode == _Frequency.friday) _autoSeatHours = null;
      if (mode == _Frequency.friday ||
          (mode == _Frequency.daily && _fee == TogetherFeeMode.hostTreat)) {
        _fee = TogetherFeeMode.aa;
        _plan = 'AA组局';
      }
      _error = null;
    });
  }

  Widget _officialStart() {
    String t(String values) => reservationText(context, values);
    final store = _store!;
    final slots = widget.fridayStartsAt.where((d) => d.isAfter(DateTime.now()));
    final current = _fridayStart != null
        ? _Frequency.friday
        : _daily
        ? _Frequency.daily
        : _Frequency.once;
    Widget choice(_Frequency mode, IconData icon, String label, String detail) {
      final selected = mode == current;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: selected ? const Color(0xff302b26) : const Color(0xff202020),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: selected
                ? const BorderSide(color: legacyGold)
                : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: ValueKey('publish-${mode.name}'),
            selected: selected,
            selectedColor: legacyGold,
            onTap: () {
              if (!selected) _selectFrequency(mode);
            },
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 7,
            ),
            leading: Icon(icon, color: legacyGold),
            title: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                detail,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ),
            trailing: Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? legacyGold : Colors.white30,
              size: 21,
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                color: legacyGold,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  store.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 19,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            store.address.startsWith(widget.cityName)
                ? store.address
                : [
                    widget.cityName,
                    if (store.address.isNotEmpty) store.address,
                  ].join(' · '),
            style: const TextStyle(color: Colors.white60, fontSize: 13),
          ),
          const SizedBox(height: 26),
          choice(
            _Frequency.once,
            Icons.event_outlined,
            t('单场活动|One-off event|單場活動|กิจกรรมครั้งเดียว'),
            t(
              '自选日期、时间和卡座|Choose the date, time and tables|自選日期、時間和卡座|เลือกวัน เวลา และโต๊ะ',
            ),
          ),
          choice(
            _Frequency.daily,
            Icons.date_range_outlined,
            t('连续多天|Daily series|連續多天|หลายวันติดต่อกัน'),
            t(
              '每天同一时段，各场独立报名|Same time each day, separate bookings|每天同一時段，各場獨立報名|เวลาเดียวกันทุกวัน แยกจองแต่ละรอบ',
            ),
          ),
          if (slots.isNotEmpty)
            choice(
              _Frequency.friday,
              Icons.event_repeat_outlined,
              t(
                '每周五 · AA 派对|Friday AA series|每週五 · AA 派對|ปาร์ตี้ AA ทุกวันศุกร์',
              ),
              t(
                '北京时间 20:00 至次日 02:00|20:00–02:00 next day, Beijing time|北京時間 20:00 至次日 02:00|20:00–02:00 วันถัดไป เวลาโดยปักกิ่ง',
              ),
            ),
          if (_fridayStart != null) ...[
            Text(
              t('选择首场日期|First Friday|選擇首場日期|เลือกวันศุกร์แรก'),
              style: const TextStyle(color: Colors.white70),
            ),
            _fridayDates(slots),
          ],
          if (widget.publication != null)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: legacyGold),
              icon: const Icon(Icons.calendar_month_outlined, size: 19),
              label: Text(
                t('管理周五排期|Manage Fridays|管理週五排期|จัดการตารางวันศุกร์'),
              ),
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => FridaySchedulePage(
                    storeRef: store.ref,
                    storeName: store.name,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fridayDates(Iterable<DateTime> slots) => Wrap(
    spacing: 10,
    children: [
      for (final slot in slots)
        ChoiceChip(
          label: Text(TogetherPartySchedule.beijingTime(slot).substring(0, 10)),
          selected: slot == _fridayStart,
          onSelected: (_) => setState(() {
            _fridayStart = slot;
            _error = null;
          }),
        ),
    ],
  );

  Widget _frequency() {
    final now = DateTime.now();
    final slots = widget.fridayStartsAt.where((t) => t.isAfter(now)).toList();
    final selected = _fridayStart != null
        ? _Frequency.friday
        : _daily
        ? _Frequency.daily
        : _Frequency.once;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CupertinoSlidingSegmentedControl<_Frequency>(
            groupValue: selected,
            thumbColor: const Color(0xFF534432),
            children: {
              _Frequency.once: Text(
                reservationText(context, '单场|One-off|單場|ครั้งเดียว'),
              ),
              _Frequency.daily: Text(
                reservationText(context, '每日固定场|Daily|每日固定場|ทุกวัน'),
              ),
              if (_fee == TogetherFeeMode.aa &&
                  (slots.isNotEmpty || _fridayStart != null))
                _Frequency.friday: Text(
                  reservationText(context, '每周五|Every Friday|每週五|ทุกวันศุกร์'),
                ),
            },
            onValueChanged: (frequency) {
              if (frequency == null || frequency == selected) return;
              _selectFrequency(frequency);
            },
          ),
          if (_fridayStart != null) ...[
            const SizedBox(height: 16),
            Text(
              reservationText(
                context,
                '首场日期 · 北京时间 20:00 至次日 02:00|First Friday · 20:00 to 02:00 next day, Beijing time|首場日期 · 北京時間 20:00 至次日 02:00|วันแรก · 20:00 ถึง 02:00 วันถัดไป ตามเวลาปักกิ่ง',
              ),
              style: const TextStyle(color: legacyGold),
            ),
            _fridayDates(slots),
          ],
        ],
      ),
    );
  }

  Widget _seatTiming() {
    final hours = _autoSeatHours;
    String label(int h) => reservationText(context, '$h 小时|$h h|$h 小時|$h ชม.');
    return Column(
      children: [
        _toggle(
          reservationText(
            context,
            '先报名后自动分桌|Assign seats after signup|先報名後自動分桌|จัดโต๊ะหลังสมัคร',
          ),
          hours == null
              ? reservationText(
                  context,
                  '当前可自选或随机选座|Guests can choose a seat or get a random one|目前可自選或隨機選座|เลือกที่นั่งเองหรือสุ่มได้',
                )
              : reservationText(
                  context,
                  '报名时不选座|No seat selection at signup|報名時不選座|ไม่เลือกที่นั่งตอนสมัคร',
                ),
          hours != null,
          (enabled) => _autoSeatHours = enabled ? 24 : null,
        ),
        if (hours != null) ...[
          _selection(
            reservationText(context, '开场前|Before start|開場前|ก่อนเริ่ม'),
            label(hours),
            () => _wheel(
              reservationText(
                context,
                '提前分桌（1 至 168 小时）|Hours before start (1–168)|提前分桌（1 至 168 小時）|จัดโต๊ะล่วงหน้า (1–168 ชั่วโมง)',
              ),
              [
                [
                  for (var h = 1; h <= TogetherPartyDraft.maxAutoSeatHours; h++)
                    label(h),
                ],
              ],
              [hours - 1],
              (v) => _autoSeatHours = v.first + 1,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
            child: Text(
              reservationText(
                context,
                '按各场开场时间分别计算。分桌前先出票，票面显示待分配。到点后报名立即补位。|Timing is set per session. Tickets show seating pending until assignment. Later signups get a seat immediately.|按各場開場時間分別計算。分桌前先出票，票面顯示待分配。到點後報名立即補位。|คำนวณเวลาจัดโต๊ะแยกแต่ละรอบ บัตรจะแสดงว่ารอจัดโต๊ะ ผู้ที่สมัครหลังถึงเวลาจะได้ที่นั่งทันที',
              ),
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _personalPage() => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _previous();
    },
    child: Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(
          children: [
            if (widget.publisherType != null)
              kingAppBar(
                context: context,
                title: _official
                    ? Text(
                        reservationText(
                          context,
                          '发布活动|Publish event|發佈活動|เผยแพร่กิจกรรม',
                        ),
                      )
                    : const Text('发布AA邀请'),
                foregroundColor: Colors.white,
                leading: KingBackButton(onPressed: _previous),
              )
            else
              SizedBox(
                height: 58,
                child: Stack(
                  children: [
                    Positioned(
                      left: 18,
                      top: 10,
                      right: 64,
                      child: Text(
                        _steps[_step],
                        key: const ValueKey('personal-step-title'),
                        style: kingSectionTitleStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      top: 0,
                      child: IconButton(
                        key: const ValueKey('personal-close'),
                        tooltip: '关闭',
                        onPressed: widget.onBack,
                        icon: Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFF223039),
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                _compactWizard ? 6 : 10,
                24,
                _compactWizard ? 8 : 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (_official)
                        Expanded(
                          child: Text(
                            _steps[_step],
                            style: const TextStyle(
                              color: legacyGold,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_step + 1} / ${_steps.length}',
                          style: const TextStyle(
                            color: Colors.white38,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(
                      _steps.length,
                      (i) => Expanded(
                        child: Container(
                          height: 3,
                          margin: EdgeInsets.only(
                            right: i == _steps.length - 1 ? 0 : 6,
                          ),
                          color: i <= _step ? legacyGold : Colors.white12,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                key: ValueKey('personal-party-step-$_step'),
                padding: EdgeInsets.zero,
                children: [
                  if (_step == 0 && _official && _store != null)
                    _officialStart()
                  else if (_step == 0) ...[
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        24,
                        _compactWizard ? 8 : 20,
                        24,
                        0,
                      ),
                      child: Material(
                        color: const Color(0xFF1C1C1E),
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            _centeredChoice(
                              '所在城市',
                              widget.cityName,
                              widget.onSelectCity,
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 20),
                              child: Divider(
                                height: 1,
                                color: Color(0xFF363638),
                              ),
                            ),
                            _centeredChoice(
                              '店铺',
                              _store?.name ?? '选择店铺',
                              () => _pickVenue(),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (widget.personal)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 12, 28, 0),
                        child: Text(
                          reservationText(
                            context,
                            '仅限已开通个人组局的门店。发布时按一桌套餐的基础消费冻结 APP 余额。|Eligible venues only. One table’s price is held in-app.|僅限已開通個人組局的門店。發布時按一桌套餐的基礎消費凍結 APP 餘額。|เฉพาะร้านที่ร่วมรายการ กันเงินในแอปตามราคาแพ็กเกจหนึ่งโต๊ะ',
                          ),
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ),
                  ],
                  if (_step == 1) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
                      child: Column(
                        children: [
                          _field('活动主题', _theme, compact: true),
                          _field('欢迎语', _welcome, lines: 2, compact: true),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(24, 0, 24, 10),
                      child: Text(
                        '选择组局方案',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final columns =
                              constraints.maxWidth >= 260 &&
                                  MediaQuery.textScalerOf(context).scale(14) <=
                                      21
                              ? 2
                              : 1;
                          final width =
                              (constraints.maxWidth - (columns - 1) * 10) /
                              columns;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              SizedBox(
                                width: width,
                                child: _planOption(
                                  'AA组局',
                                  '按消费分摊',
                                  TogetherFeeMode.aa,
                                ),
                              ),
                              if (_fridayStart == null)
                                SizedBox(
                                  width: width,
                                  child: _planOption(
                                    '男A女免',
                                    '男士分摊 · 女士免费',
                                    TogetherFeeMode.menPay,
                                  ),
                                ),
                              if (_fridayStart == null && !_daily)
                                SizedBox(
                                  width: width,
                                  child: _planOption(
                                    '我请客',
                                    '我买单 · 邀请参加',
                                    TogetherFeeMode.hostTreat,
                                  ),
                                ),
                              SizedBox(
                                width: width,
                                child: _planOption(
                                  '自定义',
                                  '自行设置参加规则',
                                  TogetherFeeMode.aa,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                  if (_step == 2)
                    _group([
                      if (_official &&
                          widget.contractRef == null &&
                          _fee != TogetherFeeMode.hostTreat)
                        _frequency(),
                      if (_fridayStart == null) ...[
                        if (_daily)
                          _selection(
                            reservationText(context, '连续天数|Days|連續天數|จำนวนวัน'),
                            reservationText(
                              context,
                              '$_dailyCount 天 · $_dailyCount 场|$_dailyCount days · $_dailyCount sessions|$_dailyCount 天 · $_dailyCount 場|$_dailyCount วัน · $_dailyCount รอบ',
                            ),
                            () => _wheel(
                              reservationText(
                                context,
                                '连续天数（2 至 31 天）|Consecutive days (2–31)|連續天數（2 至 31 天）|จำนวนวันต่อเนื่อง (2–31)',
                              ),
                              [
                                [
                                  for (
                                    var day = 2;
                                    day <= TogetherPartyDraft.maxDailyCount;
                                    day++
                                  )
                                    reservationText(
                                      context,
                                      '$day 天|$day days|$day 天|$day วัน',
                                    ),
                                ],
                              ],
                              [_dailyCount - 2],
                              (v) => _dailyCount = v.first + 2,
                            ),
                          ),
                        _selection(
                          _daily
                              ? reservationText(
                                  context,
                                  '首场开始|First start|首場開始|เริ่มรอบแรก',
                                )
                              : '预订时间：',
                          _timeText(_start),
                          () => _pickTime(true),
                          accent: true,
                        ),
                        _selection(
                          _daily
                              ? reservationText(
                                  context,
                                  '首场结束|First end|首場結束|จบรอบแรก',
                                )
                              : '结束时间：',
                          _timeText(_end),
                          () => _pickTime(false),
                          accent: true,
                        ),
                        if (widget.publisherType != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _daily
                                    ? reservationText(
                                        context,
                                        '按本机时间选择首场，每场最长 24 小时。每天按北京时间同一时段开场。|Pick the first session in local time, up to 24 hours. The time repeats daily in Beijing time.|按本機時間選擇首場，每場最長 24 小時。每天按北京時間同一時段開場。|เลือกรอบแรกตามเวลาเครื่อง สูงสุด 24 ชั่วโมงต่อรอบ เริ่มเวลาเดิมทุกวันตามเวลาปักกิ่ง',
                                      )
                                    : widget.contractRef == null
                                    ? '按本机时间选择，单场最长24小时'
                                    : '签约期（本机时间）· 单场最长24小时\n${reservationDate(widget.contractStartsAt)} 至 ${reservationDate(widget.contractEndsAt)}',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                            ),
                          ),
                        if (_daily && _start != null && _end != null)
                          _selection(
                            reservationText(
                              context,
                              '末场（北京时间）|Last session (Beijing time)|末場（北京時間）|รอบสุดท้าย (เวลาปักกิ่ง)',
                            ),
                            TogetherPartySchedule.beijingRange(
                              _start!,
                              _end!,
                              dayOffset: _dailyCount - 1,
                            ),
                            null,
                            accent: true,
                          ),
                      ],
                      _selection(
                        _official ? '预留位置：' : '签约位置：',
                        _official && _tablePool.isNotEmpty
                            ? _tablePool.map((v) => v.name).join('、')
                            : _table?.name ?? '请选择',
                        _store == null || widget.contractRef != null
                            ? null
                            : () => _pickVenue(table: true),
                      ),
                      if (widget.publisherType != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(28, 6, 28, 10),
                          child: Text(
                            _fridayStart != null
                                ? reservationText(
                                    context,
                                    '只预留首场桌位。后续每场需在「周五排期」单独选好相同桌数，才开放报名。|Reserve tables for the first session. Select the same number of tables separately for each later session in Friday schedule to open bookings.|只預留首場桌位。後續每場需在「週五排期」單獨選好相同桌數，才開放報名。|จองโต๊ะรอบแรกก่อน เลือกจำนวนโต๊ะเท่าเดิมแยกในตารางวันศุกร์เพื่อเปิดจองแต่ละรอบถัดไป',
                                  )
                                : _daily
                                ? reservationText(
                                    context,
                                    '每天预留相同桌台，各场独立报名、分桌和发券。任一天桌台冲突，整批不发布。|The same tables are reserved daily. Bookings, seating and tickets are separate for each date. A table conflict on any day stops the entire batch.|每天預留相同桌台，各場獨立報名、分桌和發券。任一天桌台衝突，整批不發布。|จองโต๊ะเดิมทุกวัน แยกการสมัคร การจัดโต๊ะ และบัตรเข้าร่วมตามรอบ หากโต๊ะชนกันวันใดจะไม่เผยแพร่ทั้งชุด',
                                  )
                                : _official
                                ? reservationText(
                                    context,
                                    '选定本场预留的卡座或包厢。分桌后调座需申请。|Reserve booths or rooms for this session. Guests must request changes after seating.|選定本場預留的卡座或包廂。分桌後調座需申請。|เลือกบูธหรือห้องสำหรับรอบนี้ หลังจัดโต๊ะต้องส่งคำขอเปลี่ยนที่นั่ง',
                                  )
                                : '使用本人按月签约的位置，编号及已加入人数对顾客公开。',
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 13,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (_official &&
                          widget.contractRef == null &&
                          _fridayStart == null)
                        _seatTiming(),
                      _selection(
                        '聚会人数：',
                        '${_capacity.text} 人',
                        _table == null
                            ? null
                            : () {
                                final max = _tableCapacity.clamp(2, 1000);
                                _wheel(
                                  '聚会人数 · 最多 $max 人',
                                  [
                                    [for (var i = 2; i <= max; i++) '$i 人'],
                                  ],
                                  [
                                    ((int.tryParse(_capacity.text) ?? 2) - 2)
                                        .clamp(0, max - 2),
                                  ],
                                  (v) => _capacity.text = '${v[0] + 2}',
                                );
                              },
                      ),
                      _selection(
                        '选套餐：',
                        _package?.name ?? '请选择',
                        _store == null ? null : _pickPackage,
                      ),
                      _selection(
                        '套餐价格：',
                        _package == null
                            ? '—'
                            : '¥${moneyAmount((_package!.baseTotalMinor / 100))} × $_packageCount 桌',
                        null,
                        accent: true,
                      ),
                      if (_official && _package != null)
                        _selection(
                          _daily
                              ? reservationText(
                                  context,
                                  '每场基础消费|Base cost per session|每場基礎消費|ค่าใช้จ่ายพื้นฐานต่อรอบ',
                                )
                              : '整场合计：',
                          '¥${moneyAmount(_package!.baseTotalMinor * _packageCount / 100)}',
                          null,
                          accent: true,
                        ),
                    ]),
                  if (_step == 3)
                    _group([
                      _selection(
                        'AI卡颜：',
                        _limitText(false),
                        () => _pickLimits(false),
                      ),
                      _selection(
                        '年龄限制：',
                        _limitText(true),
                        () => _pickLimits(true),
                      ),
                      if (widget.publisherType != null)
                        Material(
                          type: MaterialType.transparency,
                          child: _moreRules(),
                        ),
                    ]),
                  if (_step == 3)
                    _group([
                      _selection(
                        '费用方式：',
                        switch (_fee) {
                          TogetherFeeMode.aa => 'AA制',
                          TogetherFeeMode.menPay => '男A女免',
                          TogetherFeeMode.hostTreat => '我请客',
                        },
                        _fridayStart != null
                            ? null
                            : () => _wheel(
                                '费用方式',
                                [
                                  ['AA制', '男A女免', if (!_daily) '我请客'],
                                ],
                                [
                                  [
                                    TogetherFeeMode.aa,
                                    TogetherFeeMode.menPay,
                                    TogetherFeeMode.hostTreat,
                                  ].indexOf(_fee),
                                ],
                                (v) => _fee = [
                                  TogetherFeeMode.aa,
                                  TogetherFeeMode.menPay,
                                  TogetherFeeMode.hostTreat,
                                ][v[0]],
                              ),
                      ),
                      _toggle(
                        '设置男女配比',
                        _fee == TogetherFeeMode.hostTreat
                            ? '限定男女人数，参加者免费'
                            : '按人数分摊套餐',
                        _usesGenderPricing,
                        (v) {
                          if (_fee != TogetherFeeMode.menPay) _genderRatio = v;
                        },
                      ),
                      if (_usesGenderPricing || _fee == TogetherFeeMode.aa)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            children: [
                              if (_usesGenderPricing) ...[
                                _field('男士人数', _maleSeats, number: true),
                                _field('女士人数', _femaleSeats, number: true),
                              ],
                              if (_fee == TogetherFeeMode.aa)
                                _field(
                                  _usesGenderPricing ? '女士每人金额（元）' : '每人金额（元）',
                                  _price,
                                  number: true,
                                ),
                            ],
                          ),
                        ),
                      if (_fee != TogetherFeeMode.hostTreat)
                        _toggle(
                          '接受金币',
                          '10金币抵1元',
                          _allowCoins,
                          (v) => _allowCoins = v,
                        ),
                    ]),
                  if (_step == 4)
                    _group([
                      Padding(
                        padding: const EdgeInsets.fromLTRB(28, 16, 28, 0),
                        child: Column(
                          children: [
                            _field('活动介绍与包含内容', _description, lines: 3),
                            _artwork(false),
                            _artwork(true),
                          ],
                        ),
                      ),
                    ]),
                  if (_step == 4)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 4, 28, 20),
                      child: Text(
                        widget.publisherType != null
                            ? '发布前服务器会核对本店套餐、位置和签约权限，确认后开放顾客报名。'
                            : reservationText(
                                context,
                                '押金从 APP 余额冻结。参加者付款并入场核销后，按商家实收金额解冻。活动结束后剩余押金继续冻结，待确认结算。|Your deposit is held in your app balance. It is released against venue receipts after payment and check-in. Any remainder stays on hold after the event pending settlement confirmation.|押金從 APP 餘額凍結。參加者付款並入場核銷後，按商家實收金額解凍。活動結束後剩餘押金繼續凍結，待確認結算。|ระบบจะกันเงินมัดจำจากยอดเงินในแอป และคืนตามยอดรับจริงของร้านหลังชำระเงินและเช็กอิน เงินมัดจำคงเหลือหลังจบงานจะยังถูกกันไว้จนกว่าจะยืนยันการชำระบัญชี',
                              ),
                        style: const TextStyle(
                          color: Color(0xFF8B8174),
                          fontSize: 12,
                          height: 1.6,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 10,
                ),
                child: Text(
                  _error!,
                  key: const ValueKey('personal-party-error'),
                  style: const TextStyle(color: legacyPink),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                _compactWizard ? 8 : 12,
                24,
                _compactWizard ? 10 : 18,
              ),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    TextButton(
                      onPressed: _busy ? null : _previous,
                      child: const Text(
                        '\u4e0a\u4e00\u6b65',
                        style: TextStyle(color: legacyGold),
                      ),
                    ),
                    const SizedBox(width: 16),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: _busy ? null : _next,
                      style: FilledButton.styleFrom(
                        backgroundColor: legacyGold,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(kingControlHeight),
                      ),
                      child: Text(
                        _busy
                            ? '\u8bf7\u7a0d\u5019'
                            : _step == 4
                            ? widget.publisherType != null
                                  ? '确认方案与发布'
                                  : '\u786e\u8ba4\u65b9\u6848\u4e0e\u62bc\u91d1'
                            : '\u4e0b\u4e00\u6b65',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
    child: _guided ? _personalPage() : _standardPage(context),
  );

  Widget _standardPage(BuildContext context) => LegacyClubScaffold(
    title: '发起组局',
    onBack: widget.onBack,
    showMockLabel: false,
    child: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          widget.cityName,
          style: const TextStyle(color: legacyGold, fontSize: 17),
        ),
        const SizedBox(height: 18),
        _field('派对主题', _theme),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            _store?.name ?? '选择活动门店',
            style: const TextStyle(color: legacyGold),
          ),
          trailing: const Icon(Icons.chevron_right, color: legacyGold),
          onTap: _busy ? null : () => _pickVenue(),
        ),
        if (_store != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _table?.name ?? '选择卡座 / 桌台（可选）',
              style: const TextStyle(color: legacyGold),
            ),
            trailing: _table == null
                ? const Icon(Icons.chevron_right, color: legacyGold)
                : IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _table = null),
                    icon: const Icon(Icons.close, color: legacyGold),
                  ),
            onTap: _busy ? null : () => _pickVenue(table: true),
          ),
        _field('活动地点', _place),
        for (final start in [true, false])
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              start ? '开始时间' : '结束时间',
              style: const TextStyle(color: legacyGold),
            ),
            subtitle: Text(
              ((start ? _start : _end)?.toString().substring(0, 16)) ??
                  '请选择日期和时间',
              style: const TextStyle(color: Colors.white70),
            ),
            trailing: const Icon(Icons.chevron_right, color: legacyGold),
            onTap: () => _pickTime(start),
          ),
        const SizedBox(height: 16),
        _field(
          '总人数${_table == null ? '' : '（最多${_table!.maximumSeats}人）'}',
          _capacity,
          number: true,
        ),
        if (_fee != TogetherFeeMode.hostTreat)
          KingSwitchListTile(
            title: const Text('允许金币抵扣', style: TextStyle(color: legacyGold)),
            subtitle: const Text(
              '10金币抵1元，由平台补贴给门店',
              style: TextStyle(color: legacyGold),
            ),
            value: _allowCoins,
            onChanged: _busy ? null : (v) => setState(() => _allowCoins = v),
          ),
        DropdownButtonFormField<TogetherFeeMode>(
          initialValue: _fee,
          dropdownColor: const Color(0xFF202020),
          style: const TextStyle(color: legacyGold),
          items: const [
            DropdownMenuItem(value: TogetherFeeMode.aa, child: Text('AA 制')),
            DropdownMenuItem(
              value: TogetherFeeMode.menPay,
              child: Text('男 A 女免'),
            ),
            DropdownMenuItem(
              value: TogetherFeeMode.hostTreat,
              child: Text('发起者请客 · 全免'),
            ),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _fee = value);
          },
        ),
        const SizedBox(height: 18),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('设置男女比例', style: TextStyle(color: legacyGold)),
          value: _usesGenderPricing,
          onChanged: _fee == TogetherFeeMode.menPay
              ? null
              : (value) => setState(() => _genderRatio = value ?? false),
        ),
        if (_usesGenderPricing) ...[
          _field('计划男士人数', _maleSeats, number: true),
          _field('计划女士人数', _femaleSeats, number: true),
          Text(
            _fee == TogetherFeeMode.hostTreat
                ? '男女人数合计须等于总人数，参加者免费。'
                : '男女人数合计须等于总人数。按套餐基础消费计算男士分摊金额。',
            style: const TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 12),
        ],
        if (_fee == TogetherFeeMode.aa)
          _field(
            _usesGenderPricing ? '女士基础分摊金额（元）' : '每人费用（元）',
            _price,
            number: true,
          ),
        if (_loadPackages == null)
          _field('整场费用（元）', _total, number: true)
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _package?.name ?? '选择门店组局套餐',
              style: const TextStyle(color: legacyGold),
            ),
            subtitle: _package == null
                ? null
                : Text(
                    '基础消费 ¥${moneyAmount((_package!.baseTotalMinor / 100))}',
                    style: const TextStyle(color: Colors.white70),
                  ),
            onTap: _busy || _store == null ? null : _pickPackage,
          ),
        Text(
          _official
              ? '本店官方活动经服务器核验商家身份后，无需冻结押金。'
              : '签约合作者发布本人编号位置，执行合同已锁定的收益条款。',
          style: const TextStyle(color: Colors.white54, height: 1.5),
        ),
        const SizedBox(height: 18),
        _field('最低年龄（可不填，按活动当天周岁）', _minimumAge, number: true),
        _field('最高年龄（可不填）', _maximumAge, number: true),
        _moreRules(),
        _field('活动介绍与包含内容', _description, lines: 4),
        _artwork(false),
        const SizedBox(height: 14),
        _artwork(true),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_error!, style: const TextStyle(color: legacyPink)),
          ),
        FilledButton(
          onPressed: _busy ? null : _review,
          style: FilledButton.styleFrom(
            backgroundColor: legacyGold,
            foregroundColor: Colors.black,
          ),
          child: Text(_busy ? '请稍候' : '下一步 · 确认押金与规则'),
        ),
      ],
    ),
  );
}
