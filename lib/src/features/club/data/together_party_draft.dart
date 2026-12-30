import 'together_play.dart';
import 'together_rule_summary.dart';
import 'together_store.dart';

enum TogetherArtworkStatus { approved, pending, rejected }

class TogetherPackage {
  const TogetherPackage({
    required this.ref,
    required this.storeRef,
    required this.name,
    required this.baseTotalMinor,
  });
  final String ref, storeRef, name;
  final int baseTotalMinor;
}

class TogetherArtwork {
  const TogetherArtwork({
    required this.ref,
    required this.name,
    required this.url,
    required this.status,
    this.rejectionReason,
  });
  final String ref, name, url;
  final TogetherArtworkStatus status;
  final String? rejectionReason;
}

class TogetherPartySchedule {
  const TogetherPartySchedule({this.contractStartsAt, this.contractEndsAt});

  final DateTime? contractStartsAt, contractEndsAt;
  static const fridayDuration = Duration(hours: 6);

  static String beijingTime(DateTime instant) => instant
      .toUtc()
      .add(const Duration(hours: 8))
      .toIso8601String()
      .substring(0, 16)
      .replaceFirst('T', ' ');

  static String beijingRange(
    DateTime start,
    DateTime end, {
    int dayOffset = 0,
  }) {
    final offset = Duration(days: dayOffset);
    final from = beijingTime(start.add(offset));
    final to = beijingTime(end.add(offset));
    return from.substring(0, 10) == to.substring(0, 10)
        ? '$from – ${to.substring(11)}'
        : '$from\n→ $to';
  }

  static bool isFridayStart(DateTime instant) {
    final utc = instant.toUtc();
    return utc.weekday == DateTime.friday &&
        utc == DateTime.utc(utc.year, utc.month, utc.day, 12);
  }

  DateTime latestEnd(DateTime start) {
    final limit = start.add(const Duration(hours: 24));
    final end = contractEndsAt;
    return end != null && end.isBefore(limit) ? end.toLocal() : limit;
  }

  String? validate(DateTime? start, DateTime? end, DateTime now) {
    if (start == null || end == null) return '请选择活动开始和结束时间';
    if (!start.isAfter(now)) return '活动开始时间需晚于当前时间';
    if (!end.isAfter(start)) return '结束时间需晚于开始时间';
    if (contractStartsAt?.isAfter(start) == true ||
        contractEndsAt?.isBefore(end) == true) {
      return '活动开始和结束时间须在签约期内';
    }
    if (end.isAfter(latestEnd(start))) return '单场活动最长24小时';
    return null;
  }
}

/// Creation input only. The server must recheck table capacity, asset approval,
/// authenticated host rights and quote the wallet hold before publication.
class TogetherPartyDraft {
  const TogetherPartyDraft({
    required this.theme,
    required this.cityCode,
    required this.store,
    required this.place,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.feeMode,
    required this.priceMinor,
    required this.totalCostMinor,
    required this.description,
    required this.background,
    required this.poster,
    this.additionalPosters = const [],
    this.official = false,
    this.weeklyFriday = false,
    this.dailyCount = 1,
    this.autoSeatHours,
    this.contractRef,
    this.schedule = const TogetherPartySchedule(),
    this.allowCoins = false,
    this.table,
    this.tablePool = const [],
    this.package,
    this.maleSeats,
    this.femaleSeats,
    this.femaleBasePriceMinor,
    this.eligibilityRules = const {},
  });
  final String theme, cityCode, place, description;
  final TogetherStore store;
  final bool official, allowCoins, weeklyFriday;
  static const maxDailyCount = 31;
  final int dailyCount;
  static const maxAutoSeatHours = 168;
  final int? autoSeatHours;
  final String? contractRef;
  final TogetherPartySchedule schedule;
  bool get backedPublication => official || contractRef != null;
  final TogetherTable? table;
  final List<TogetherTable> tablePool;
  List<TogetherTable> get reservedTables =>
      official ? (tablePool.isNotEmpty ? tablePool : [?table]) : [?table];
  int get packageCount => official ? reservedTables.length : 1;
  final TogetherPackage? package;
  final int? maleSeats, femaleSeats, femaleBasePriceMinor;
  final Map<String, dynamic> eligibilityRules;
  String get storeRef => store.ref;
  String? get tableRef => table?.ref;
  final DateTime startsAt, endsAt;
  final int capacity, priceMinor, totalCostMinor;
  final TogetherFeeMode feeMode;
  final TogetherArtwork background, poster;
  final List<TogetherArtwork> additionalPosters;
  List<TogetherArtwork> get posters => [poster, ...additionalPosters];

  String? validate({required DateTime now}) {
    try {
      togetherRuleSummary(eligibilityRules);
    } on FormatException {
      return '请检查活动参加条件';
    }
    if (theme.trim().isEmpty || theme.trim().length > 30) {
      return '请填写30字以内的派对主题';
    }
    if (cityCode.isEmpty || place.trim().isEmpty) return '请选择城市并填写活动地点';
    if (store.ref.isEmpty || store.cityCode != cityCode) return '请选择当前城市的门店';
    if (package != null &&
        (package!.storeRef != storeRef ||
            package!.baseTotalMinor * packageCount != totalCostMinor)) {
      return '请重新选择该门店的套餐';
    }
    if (table != null && (table!.ref.isEmpty || table!.storeRef != store.ref)) {
      return '请重新选择该门店的桌台';
    }
    if (official &&
        (reservedTables.isEmpty ||
            reservedTables.length > 30 ||
            reservedTables.map((v) => v.ref).toSet().length !=
                reservedTables.length ||
            reservedTables.any(
              (v) =>
                  v.ref.isEmpty || v.storeRef != storeRef || v.maximumSeats < 2,
            ))) {
      return '请选择1至30个本店预留位置，请勿重复';
    }
    final timeError = schedule.validate(startsAt, endsAt, now);
    if (timeError != null) return timeError;
    if (autoSeatHours case final hours?) {
      if (!official || contractRef != null || weeklyFriday) {
        return '仅门店官方单场和每日固定场可设置自动分桌时间';
      }
      if (hours < 1 || hours > maxAutoSeatHours) {
        return '自动分桌时间请选择开场前1至$maxAutoSeatHours小时';
      }
    }
    if (dailyCount < 1 || dailyCount > maxDailyCount) {
      return '每日固定场请选择2至$maxDailyCount天';
    }
    if (dailyCount > 1 &&
        (!official ||
            contractRef != null ||
            weeklyFriday ||
            feeMode == TogetherFeeMode.hostTreat)) {
      return '每日固定场仅限门店官方的AA组局或男A女免，不可同时选择每周五';
    }
    if (weeklyFriday &&
        (!official ||
            contractRef != null ||
            feeMode != TogetherFeeMode.aa ||
            !TogetherPartySchedule.isFridayStart(startsAt) ||
            endsAt.difference(startsAt) !=
                TogetherPartySchedule.fridayDuration)) {
      return '请重新选择商家 AA 活动的周五首场';
    }
    if (capacity < 2) return '总人数至少为2人';
    if (maleSeats != null ||
        femaleSeats != null ||
        femaleBasePriceMinor != null) {
      if (maleSeats == null ||
          femaleSeats == null ||
          femaleBasePriceMinor == null ||
          maleSeats! < 0 ||
          femaleSeats! < 0 ||
          femaleBasePriceMinor! < 0 ||
          maleSeats! + femaleSeats! != capacity) {
        return '男女人数合计必须等于总人数';
      }
    }
    if (table != null && table!.maximumSeats < 2) return '该桌台暂不可用于组局';
    if (official &&
        capacity >
            reservedTables.fold<int>(0, (sum, v) => sum + v.maximumSeats)) {
      return '总人数不能超过预留位置的合计容量';
    }
    if (!official && table != null && capacity > table!.maximumSeats) {
      return '总人数不能超过桌台容量';
    }
    if (priceMinor < 0 || totalCostMinor < 0) return '费用不能为负数';
    if (feeMode == TogetherFeeMode.hostTreat && priceMinor != 0) {
      return '请客局参加者费用应为零';
    }
    if (posters.length > 3 ||
        posters.map((p) => p.ref).toSet().length != posters.length) {
      return '活动海报最多三张，请勿重复选择';
    }
    if (background.status != TogetherArtworkStatus.approved ||
        posters.any((p) => p.status != TogetherArtworkStatus.approved)) {
      return '背景和海报审核通过后才能发布';
    }
    return null;
  }

  static int? parseMoney(String value) {
    final text = value.trim();
    if (!RegExp(r'^\d{1,7}(\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    return int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  }
}
