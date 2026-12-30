import 'package:kingclub/src/core/formatters/money.dart';

import 'dart:typed_data';

const fridaySeatingRules =
    '周四中午 12:00（北京时间）统一配桌，之后报名自动补位。\n'
    '开场前已付款不足 10 人时，门店可取消本场，未操作则照常开场。\n'
    '取消后退还实付金额和抵扣权益，退款到账时间以支付渠道为准。';

String togetherAutoSeatTime(DateTime startsAtUtc, int hours) {
  final beijing = startsAtUtc.add(Duration(hours: 8 - hours));
  return beijing.toIso8601String().substring(0, 16).replaceFirst('T', ' ');
}

enum TogetherFeeMode { aa, menPay, hostTreat }

enum TogetherGender { male, female, unspecified }

enum TogetherJoinState {
  available,
  pendingPayment,
  joined,
  full,
  closed,
  cancelled,
}

class TogetherParticipant {
  const TogetherParticipant({
    required this.name,
    this.avatar,
    this.gender = TogetherGender.unspecified,
    this.seatIndex,
    this.avatarBytes,
    this.isMe = false,
    this.account,
    this.tableRef,
  });
  final String name;
  final String? avatar;
  final TogetherGender gender;
  final int? seatIndex;
  final Uint8List? avatarBytes;
  final bool isMe;
  final String? account, tableRef;
}

class TogetherActivityTable {
  const TogetherActivityTable({
    required this.ref,
    required this.name,
    required this.capacity,
    required this.maleSeats,
    required this.femaleSeats,
    this.participants = const [],
    this.reservedSeats = const [],
    this.genderRestricted = true,
  });
  final String ref, name;
  final int capacity, maleSeats, femaleSeats;
  final List<TogetherParticipant> participants;
  final List<int> reservedSeats;
  final bool genderRestricted;
}

class TogetherSeatChoice {
  const TogetherSeatChoice.random() : tableRef = null, seatIndex = null;
  const TogetherSeatChoice.selected(this.tableRef, this.seatIndex);
  final String? tableRef;
  final int? seatIndex;
  Map<String, dynamic> toJson() => {
    'mode': tableRef == null ? 'random' : 'selected',
    if (tableRef != null) 'tableRef': tableRef,
    if (seatIndex != null) 'seatIndex': seatIndex,
  };
}

class TogetherMemberReceipt {
  const TogetherMemberReceipt({
    required this.method,
    required this.paidAt,
    required this.paidMinor,
    this.couponName,
    required this.couponDiscountMinor,
    required this.coins,
    required this.coinDiscountMinor,
    this.refundStatus,
    this.refundMinor,
    this.returnedCoins,
    required this.couponRestored,
    this.compensationMinor,
    this.refundRef,
  });

  final String method;
  final DateTime paidAt;
  final int paidMinor, couponDiscountMinor, coins, coinDiscountMinor;
  final String? couponName, refundStatus, refundRef;
  final int? refundMinor, returnedCoins, compensationMinor;
  final bool couponRestored;
}

class TogetherPackageInfo {
  const TogetherPackageInfo(this.names, this.description, this.count);

  final Map<String, String> names, description;
  final int count;

  String summary(String locale) {
    final name = names[locale] ?? names['zh-CN']!;
    final content = description[locale] ?? description['zh-CN']!;
    final quantity = switch (locale) {
      'en' => '× $count (shared across the event)',
      'zh-TW' => '× $count 份（全場共享）',
      'th' => '× $count ชุด (ใช้ร่วมกันทั้งงาน)',
      _ => '× $count 份（全场共享）',
    };
    return '$name $quantity\n$content';
  }
}

/// Read projection. Prices, membership state and capacity come from the service.
class TogetherParty {
  const TogetherParty({
    required this.ref,
    required this.theme,
    required this.cityCode,
    required this.cityName,
    required this.storeRef,
    required this.storeName,
    required this.startsAt,
    required this.endsAt,
    required this.hostName,
    required this.merchantHost,
    this.collaboratorHost = false,
    required this.place,
    required this.capacity,
    required this.participants,
    required this.feeMode,
    required this.priceMinor,
    required this.state,
    this.activityEnded = false,
    this.scheduleOnly = false,
    this.bookingUnavailable = false,
    this.offerUnavailable = false,
    this._weeklyFriday,
    this._autoSeatHours,
    this.showAfterEnd = false,
    this.activityCancelled = false,
    required this.description,
    this.packageInfo,
    required this.rules,
    this.backgroundUrl,
    this.posterUrl,
    this.posterUrls = const [],
    this.storeLogo,
    this.assignedTable,
    this.ticketNumber,
    this.admissionCode,
    this.admissionExpiresAt,
    this.admissionUsed = false,
    this.admissionUnavailable = false,
    this.allowCoins = false,
    this.seatGenders = const [],
    this.eligible,
    this.eligibilityReasons = const [],
    this.personalBasePriceMinor,
    this.ageSurchargeMinor,
    this.personalPriceMinor,
    this.confirmedCount,
    this.bookingStatus,
    this.bookingRef,
    this.bookingPayableMinor,
    this.myReceipt,
    this.hostAvatar,
    this.hostIntroduction = '',
    this.sessions = const [],
    this.cardKicker,
    this.cardLayout = 'editorial',
    this.cardPublisher,
    this.cardStoreName,
    this.cardStoreSubtitle,
    this.tables = const [],
    this.myGender = TogetherGender.unspecified,
    this.seatChangePending = false,
    this.hostAvatarBytes,
    this.seatRequests = const [],
  });
  final String ref,
      theme,
      cityCode,
      cityName,
      storeRef,
      storeName,
      hostName,
      place,
      description,
      rules;
  final DateTime startsAt, endsAt;
  final bool merchantHost;
  final bool collaboratorHost;
  final bool activityEnded;
  final bool scheduleOnly;
  final bool bookingUnavailable;
  final bool offerUnavailable;
  bool get bookingOpen => !bookingUnavailable && !bookingClosed;
  final bool showAfterEnd;
  final bool? _weeklyFriday;
  bool get weeklyFriday => merchantHost && _weeklyFriday == true;
  final int? _autoSeatHours;
  int? get autoSeatHours =>
      merchantHost && !weeklyFriday ? _autoSeatHours : null;
  bool get autoSeating => weeklyFriday || autoSeatHours != null;
  String? get autoSeatNotice {
    final hours = autoSeatHours;
    if (hours == null) return null;
    final time = togetherAutoSeatTime(startsAtUtc, hours);
    return '预计 $time（北京时间）统一分桌，之后报名自动补位。';
  }

  // The calendar stores Beijing wall-clock values even on a phone in another zone.
  static DateTime _beijingInstant(DateTime time) => DateTime.utc(
    time.year,
    time.month,
    time.day,
    time.hour - 8,
    time.minute,
    time.second,
  );
  DateTime get startsAtUtc => _beijingInstant(startsAt);
  DateTime get endsAtUtc => _beijingInstant(endsAt);
  bool get bookingClosed =>
      hasEnded ||
      (weeklyFriday && !DateTime.now().toUtc().isBefore(startsAtUtc));
  DateTime nextFridayStart(DateTime now) {
    final local = now.toUtc().add(const Duration(hours: 8));
    final day = local.day + (DateTime.friday - local.weekday + 7) % 7;
    final friday = DateTime(
      local.year,
      local.month,
      day,
      startsAt.hour,
      startsAt.minute,
    );
    final previous = friday.subtract(const Duration(days: 7));
    final venueNow = DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
    return previous.add(endsAt.difference(startsAt)).isAfter(venueNow)
        ? previous
        : friday;
  }

  // A calendar entry cannot inherit bookings or tickets from the template.
  TogetherParty scheduleAt(({String ref, DateTime startsAt}) session) =>
      TogetherParty(
        ref: session.ref,
        scheduleOnly: true,
        weeklyFriday: true,
        theme: theme,
        cityCode: cityCode,
        cityName: cityName,
        storeRef: storeRef,
        storeName: storeName,
        startsAt: session.startsAt,
        endsAt: session.startsAt.add(endsAt.difference(startsAt)),
        hostName: hostName,
        merchantHost: merchantHost,
        collaboratorHost: collaboratorHost,
        place: place,
        capacity: capacity,
        participants: const [],
        feeMode: feeMode,
        priceMinor: priceMinor,
        state: TogetherJoinState.available,
        description: description,
        rules: rules,
        backgroundUrl: backgroundUrl,
        posterUrl: posterUrl,
        posterUrls: posterUrls,
        storeLogo: storeLogo,
        hostAvatar: hostAvatar,
        hostIntroduction: hostIntroduction,
        cardLayout: cardLayout,
        cardPublisher: cardPublisher,
        cardStoreName: cardStoreName,
        cardStoreSubtitle: cardStoreSubtitle,
      );
  final bool activityCancelled;
  bool get visibleInFeed => (!hasEnded || showAfterEnd) && !activityCancelled;
  String get publisherLabel => merchantHost
      ? '商家'
      : collaboratorHost
      ? '合作者'
      : '会员';
  final int capacity, priceMinor;
  final TogetherPackageInfo? packageInfo;
  final List<TogetherParticipant> participants;
  final TogetherFeeMode feeMode;
  final TogetherJoinState state;
  final String? backgroundUrl, posterUrl;
  final List<String> posterUrls;

  /// Multi-poster activities take precedence over the original single image.
  List<String> get detailPosters => posterUrls.isNotEmpty
      ? posterUrls.take(3).toList(growable: false)
      : [if (posterUrl != null && posterUrl!.isNotEmpty) posterUrl!];

  /// Merchant-provided image reference; never assume every store is KING.
  final String? storeLogo;
  final String? hostAvatar;
  final String hostIntroduction;
  final List<({String ref, DateTime startsAt})> sessions;
  final String? cardKicker, cardPublisher;
  final String cardLayout;
  final String? cardStoreName, cardStoreSubtitle;
  bool get displaysStoreBranding => merchantHost || cardPublisher == 'store';
  String get cardPublisherName =>
      displaysStoreBranding ? cardStoreName ?? storeName : hostName;
  String get cardPublisherSubtitle => displaysStoreBranding
      ? cardStoreSubtitle ?? hostIntroduction
      : hostIntroduction;
  final List<TogetherActivityTable> tables;

  // The top-level participant index is roster order, not a physical seat.
  ({TogetherActivityTable table, int index})? get mySeat {
    if (admissionUnavailable) return null;
    for (final table in tables) {
      // A renamed table must not replace the admission snapshot.
      if (admissionUsed && hasAssignedTable && table.name != assignedTable) {
        continue;
      }
      for (final person in table.participants) {
        if (person.isMe && person.seatIndex != null) {
          return (table: table, index: person.seatIndex!);
        }
      }
    }
    return null;
  }

  final TogetherGender myGender;
  final bool seatChangePending;
  final Uint8List? hostAvatarBytes;
  final List<Map<String, dynamic>> seatRequests;

  /// Server-assigned position. Signed collaborator positions are public before
  /// purchase; merchant blind positions are disclosed after confirmation only.
  final String? assignedTable;

  /// Authenticated member's credential projection; never derive from party ID.
  final String? ticketNumber, admissionCode;
  final bool admissionUsed, admissionUnavailable, allowCoins;
  final DateTime? admissionExpiresAt;
  TogetherParty withAdmission({
    required String number,
    String? code,
    DateTime? expiresAt,
  }) => TogetherParty(
    ref: ref,
    theme: theme,
    cityCode: cityCode,
    cityName: cityName,
    storeRef: storeRef,
    storeName: storeName,
    startsAt: startsAt,
    endsAt: endsAt,
    hostName: hostName,
    merchantHost: merchantHost,
    collaboratorHost: collaboratorHost,
    place: place,
    capacity: capacity,
    participants: participants,
    feeMode: feeMode,
    priceMinor: priceMinor,
    state: state,
    activityEnded: activityEnded,
    weeklyFriday: weeklyFriday,
    autoSeatHours: autoSeatHours,
    bookingUnavailable: bookingUnavailable,
    offerUnavailable: offerUnavailable,
    showAfterEnd: showAfterEnd,
    activityCancelled: activityCancelled,
    description: description,
    packageInfo: packageInfo,
    rules: rules,
    backgroundUrl: backgroundUrl,
    posterUrl: posterUrl,
    posterUrls: posterUrls,
    storeLogo: storeLogo,
    hostAvatar: hostAvatar,
    hostIntroduction: hostIntroduction,
    sessions: sessions,
    cardKicker: cardKicker,
    cardLayout: cardLayout,
    cardPublisher: cardPublisher,
    cardStoreName: cardStoreName,
    cardStoreSubtitle: cardStoreSubtitle,
    tables: tables,
    myGender: myGender,
    seatChangePending: seatChangePending,
    hostAvatarBytes: hostAvatarBytes,
    seatRequests: seatRequests,
    assignedTable: assignedTable,
    ticketNumber: number,
    admissionCode: code,
    admissionExpiresAt: expiresAt,
    admissionUsed: admissionUsed,
    admissionUnavailable: admissionUnavailable,
    allowCoins: allowCoins,
    seatGenders: seatGenders,
    eligible: eligible,
    eligibilityReasons: eligibilityReasons,
    personalBasePriceMinor: personalBasePriceMinor,
    ageSurchargeMinor: ageSurchargeMinor,
    personalPriceMinor: personalPriceMinor,
    confirmedCount: confirmedCount,
    bookingStatus: bookingStatus,
    bookingRef: bookingRef,
    bookingPayableMinor: bookingPayableMinor,
    myReceipt: myReceipt,
  );

  /// Confirmed participation; pending payment is never an admission ticket.
  bool get hasAdmissionTicket => state == TogetherJoinState.joined;
  bool get hasActiveTicket =>
      hasAdmissionTicket && !activityCancelled && !hasEnded && !admissionUsed;
  bool get hasEnded => activityEnded || state == TogetherJoinState.closed;
  bool get hasAssignedTable =>
      hasAdmissionTicket &&
      assignedTable != null &&
      assignedTable!.trim().isNotEmpty;
  final List<TogetherGender> seatGenders;
  final bool? eligible;
  final List<String> eligibilityReasons;
  final int? personalBasePriceMinor, ageSurchargeMinor, personalPriceMinor;
  final int? confirmedCount;
  final String? bookingStatus;
  // Cancellation precedes the refund. Keep the original payment state intact.
  String? get bookingRecordStatus {
    if (!activityCancelled && bookingStatus == 'pending' && bookingClosed) {
      return 'expired';
    }
    if (!activityCancelled || bookingStatus == 'refunded' || admissionUsed) {
      return bookingStatus;
    }
    return bookingStatus == 'paid' ? 'refunding' : 'cancelled';
  }

  final String? bookingRef;
  final int? bookingPayableMinor;
  final TogetherMemberReceipt? myReceipt;
  bool get pendingFreeConfirmation =>
      bookingStatus == 'pending' && bookingPayableMinor == 0;
  bool get useBookingQuote =>
      hasAdmissionTicket ||
      bookingStatus == 'paid' ||
      bookingStatus == 'paying';

  String? get personalQuoteLabel {
    if (!useBookingQuote && eligible == false) return null;
    final amount = useBookingQuote ? bookingPayableMinor : personalPriceMinor;
    if (amount == null) return null;
    return amount == 0 ? '免费参加' : '¥${moneyCents(amount)}';
  }

  int get participantCount => confirmedCount ?? participants.length;

  int get remaining => (capacity - participantCount).clamp(0, capacity);
  String get feeLabel => switch (feeMode) {
    TogetherFeeMode.aa => 'AA 制',
    TogetherFeeMode.menPay => '男 A 女免',
    TogetherFeeMode.hostTreat => '发起者请客 · 全免',
  };
  String get priceLabel {
    if (feeMode == TogetherFeeMode.hostTreat) return '免费参加';
    final whole = priceMinor ~/ 100;
    final cents = priceMinor % 100;
    final amount = cents == 0
        ? '$whole'
        : '$whole.${cents.toString().padLeft(2, '0')}';
    return '¥${groupMoney(amount)}/${feeMode == TogetherFeeMode.menPay ? '男士' : '人'}';
  }

  TogetherJoinState get actionState =>
      state == TogetherJoinState.available && remaining == 0
      ? TogetherJoinState.full
      : state;
  String get actionLabel => switch (actionState) {
    TogetherJoinState.available => '抢定',
    TogetherJoinState.pendingPayment =>
      pendingFreeConfirmation ? '确认报名' : '继续支付',
    TogetherJoinState.joined => '入场码',
    TogetherJoinState.full => '已满员',
    TogetherJoinState.closed => '已截止',
    TogetherJoinState.cancelled => '已取消',
  };
  bool get canAct =>
      !scheduleOnly &&
      (bookingOpen || hasAdmissionTicket || bookingStatus == 'paying') &&
      (eligible != false || hasAdmissionTicket) &&
      const {
        TogetherJoinState.available,
        TogetherJoinState.pendingPayment,
        TogetherJoinState.joined,
      }.contains(actionState);
}

abstract interface class TogetherPlayRepository {
  Future<List<TogetherParty>> list({
    required String cityCode,
    required DateTime date,
  });
  Future<TogetherParty> detail(String ref);
}

abstract interface class TogetherAdmissionRepository {
  Future<TogetherParty> admission(String ref, {bool statusOnly = false});
}

class TogetherRemovalMember {
  const TogetherRemovalMember(this.bookingRef, this.name, this.admitted);
  final String bookingRef, name;
  final bool admitted;
}

class TogetherRemovalMembers {
  const TogetherRemovalMembers(this.canManage, this.items, this.next);
  final bool canManage;
  final List<TogetherRemovalMember> items;
  final String? next;
}

class TogetherRemovalQuote {
  const TogetherRemovalQuote(
    this.bookingRef,
    this.refundMinor,
    this.participantCompensationMinor,
    this.merchantCompensationMinor,
    this.totalMinor,
    this.methods,
  );
  final String bookingRef;
  final int refundMinor,
      participantCompensationMinor,
      merchantCompensationMinor,
      totalMinor;
  final List<String> methods;
}

abstract interface class TogetherRemovalRepository {
  Future<TogetherRemovalMembers> removalMembers(
    String partyRef, {
    String? after,
  });
  Future<TogetherRemovalQuote> removalQuote(String partyRef, String bookingRef);
  Future<void> payRemoval(
    String partyRef,
    TogetherRemovalQuote quote, {
    required String requestRef,
    required String method,
  });
}
