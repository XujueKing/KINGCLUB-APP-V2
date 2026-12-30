import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/club/data/together_party_draft.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/data/together_store.dart';

void main() {
  test('official daily dates and automatic seating rules', () {
    const artwork = TogetherArtwork(
      ref: 'art',
      name: '海报',
      url: 'art.png',
      status: TogetherArtworkStatus.approved,
    );
    String? validate(
      int days, {
      bool official = true,
      String? contract,
      bool weekly = false,
      int? hours,
      TogetherFeeMode fee = TogetherFeeMode.aa,
    }) => TogetherPartyDraft(
      official: official,
      contractRef: contract,
      weeklyFriday: weekly,
      autoSeatHours: hours,
      dailyCount: days,
      theme: '活动',
      cityCode: '430200',
      store: const TogetherStore(
        ref: 's',
        name: '门店',
        cityCode: '430200',
        address: '地址',
      ),
      place: '地址',
      startsAt: DateTime.utc(2030, 1, 11, 12),
      endsAt: DateTime.utc(2030, 1, 11, 18),
      capacity: 10,
      feeMode: fee,
      priceMinor: 0,
      totalCostMinor: 100000,
      description: '说明',
      background: artwork,
      poster: artwork,
      table: const TogetherTable(
        ref: 'a',
        storeRef: 's',
        name: 'A01',
        maximumSeats: 10,
      ),
      package: const TogetherPackage(
        ref: 'p',
        storeRef: 's',
        name: '套餐',
        baseTotalMinor: 100000,
      ),
    ).validate(now: DateTime.utc(2030, 1, 10));

    expect(validate(1, weekly: true), isNull);
    expect(validate(2), isNull);
    expect(validate(31, fee: TogetherFeeMode.menPay), isNull);
    expect(validate(0), isNotNull);
    expect(validate(32), isNotNull);
    expect(validate(2, official: false), isNotNull);
    expect(validate(2, contract: 'contract'), isNotNull);
    expect(validate(2, weekly: true), isNotNull);
    expect(validate(2, fee: TogetherFeeMode.hostTreat), isNotNull);
    expect(validate(1, hours: 1), isNull);
    expect(validate(2, hours: 168), isNull);
    expect(validate(1, hours: 0), isNotNull);
    expect(validate(2, hours: 169), isNotNull);
    expect(validate(1, hours: 24, official: false), isNotNull);
    expect(validate(1, hours: 24, contract: 'contract'), isNotNull);
    expect(validate(1, hours: 24, weekly: true), isNotNull);
  });
}
