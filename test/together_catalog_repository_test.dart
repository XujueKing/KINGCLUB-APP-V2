import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/club/data/secure_together_play_repository.dart';
import 'package:kingclub/src/features/club/data/together_feed.dart';

void main() {
  test(
    'real paid participant avatar and own seat survive repository parsing',
    () async {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => {
          'account': {'userAccount': 'member-test'},
          'sessionId': 'session',
          'apiKeyId': 'key',
          'apiKey': 'secret',
        },
        request: (_, _, _) async => {
          'result': {
            'item': {
              'ref': 'party',
              'sessions': [{'ref': 'next-party', 'startsAt': '2030-01-09T12:00:00.000Z'}],
              'theme': '聚会',
              'cityCode': '430200',
              'storeRef': 'store',
              'storeName': '门店',
              'startsAt': '2030-01-01T12:00:00.000Z',
              'endsAt': '2030-01-01T16:00:00.000Z',
              'capacity': 8,
              'confirmedCount': 1,
              'myBookingStatus': 'paid',
              'ticketNumber': 'ticket',
              'assignedTable': '888',
              'priceCents': '0',
              'feeMode': 'host_treat',
              'place': '地点',
              'description': '说明',
              'backgroundUrl': 'https://example.test/a',
              'posterUrl': 'https://example.test/a',
              'eligibility': {
                'eligible': true,
                'reasons': [],
                'payableCents': '0',
              },
              'participants': [
                {
                  'name': '本人',
                  'gender': 1,
                  'seatIndex': 0,
                  'avatarBase64': 'AQID',
                  'isMe': true,
                },
              ],
            },
          },
        },
      );
      final party = await repo.detail('party');
      expect(party.sessions.single.ref, 'next-party');
      expect(party.sessions.single.startsAt, DateTime(2030, 1, 9, 20));
      expect(party.hasAdmissionTicket, isTrue);
      expect(party.participants.single.isMe, isTrue);
      expect(party.participants.single.avatarBytes, [1, 2, 3]);
      expect(party.participants.single.seatIndex, 0);
    },
  );
  final session = <String, dynamic>{
    'account': {'userAccount': 'member-test'},
    'sessionId': 'session-test',
    'apiKeyId': 'key-test',
    'apiKey': 'secret-test',
  };
  test('hosted parties and deposit history use the owner session and venue time', () async {
    final party = {
      'ref': 'my-party',
      'theme': '周末组局',
      'storeName': '门店',
      'publisherType': 'personal',
      'status': 'ended',
      'startsAt': '2030-01-01T12:00:00.000Z',
      'endsAt': '2030-01-01T18:00:00.000Z',
      'capacity': 8,
      'paidCount': 4,
      'admittedCount': 3,
      'deposit': {'totalCents': '10000', 'releasedCents': '3000', 'remainingCents': '7000'},
    };
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (id, p, _) async {
        expect(id, 'K261004001985');
        expect(p, isNot(contains('userAccount')));
        expect(p['limit'], 20);
        if (p['view'] == 'hosted') {
          return {'result': {'view': 'hosted', 'items': [
            party,
            {...party, 'ref': 'shop', 'publisherType': 'official', 'deposit': null},
          ], 'next': 'shop'}};
        }
        expect(p['after'], '9');
        return {'result': {
          'view': 'depositHistory',
          'party': party,
          'items': [
            {'kind': 'paid_release', 'paidCents': '3000', 'amountCents': '3000', 'createdAt': '2030-01-01T16:12:00.123000Z'},
          ],
          'next': '4',
        }};
      },
    );
    final home = await repo.hosted();
    expect(home.items.first.deposit?.remainingCents, 7000);
    expect(home.items.last.deposit, isNull);
    expect(home.next, 'shop');
    final ledger = await repo.depositHistory('my-party', after: '9');
    expect(ledger.entries.single.createdAt, DateTime(2030, 1, 2, 0, 12, 0, 123));
    expect(ledger.entries.single.amountCents, 3000);
    expect(ledger.next, '4');
    await expectLater(repo.depositHistory('other', after: '9'), throwsA(anything));
  });
  Map<String, dynamic> row(String ref) => {
    'confirmedCount': 0,
    'myBookingStatus': null,
    'ref': ref,
    'theme': '活动',
    'cityCode': '430200',
    'storeRef': 'store-test',
    'storeName': '门店',
    'storeLogo': 'https://example.test/store-logo.png',
    'startsAt': '2030-01-01T16:00:00.000Z',
    'endsAt': '2030-01-01T20:00:00.000Z',
    'capacity': 10,
    'priceCents': '15000',
    'feeMode': 'aa',
    'place': '活动地点',
    'description': '说明',
    'backgroundUrl': 'https://example.test/a.jpg',
    'posterUrl': 'https://example.test/b.jpg',
  };
  test('Today uses one bounded cross-date call with the exact selected scope', () async {
    final repo = SecureTogetherPlayRepository(readSession: () async => session, request: (id, p, _) async {
      expect(id, 'K261004001985'); expect(p['view'], 'recommendations'); expect(p['limit'], 20);
      expect(p.containsKey('startsFrom'), isFalse); expect(p['storeRef'], 'store-test');
      return {'result': {'view': p['view'], 'cityCode': p['cityCode'], 'storeRef': p['storeRef'], 'date': p['date'],
        'items': [row('future')], 'next': null, 'viewer': {'avatarBase64':'AQID'}}};
    });
    final page = await repo.feed(view: TogetherFeedView.recommendations, cityCode: '430200', storeRef: 'store-test');
    expect(page.items.single.ref, 'future'); expect(page.avatarBytes, [1,2,3]);
  });
  test('feed rejects swapped scopes and stale sessions, without daily fallback', () async {
    for (final mode in ['city','view','session','cursor']) {
      var current = session;
      final repo = SecureTogetherPlayRepository(readSession: () async => current, request: (_, p, _) async {
        if (mode == 'session') current = {...session,'sessionId':'other'};
        return {'result': {'view': mode == 'view' ? 'tickets' : p['view'], 'cityCode': mode == 'city' ? 'other-city' : p['cityCode'], 'storeRef':null,'date':null,
          'items':[row('future')], 'next':mode == 'cursor' ? 'other' : null}};
      });
      await expectLater(repo.feed(view: TogetherFeedView.recommendations,cityCode:'430200'), throwsA(anything));
    }
  });
  test('member feeds preserve service receipts and older records', () async {
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (id, params, _) async {
        expect(id, 'K261004001985');
        return {
          'result': {
            'view': params['view'],
            'items': [
              {
                ...row('returned'),
                'myBookingStatus': 'refunded',
                'myReceipt': {
                  'method': 'wechat',
                  'paidAt': '2026-10-03T01:02:03.000Z',
                  'paidCents': '4521',
                  'couponName': '活动券',
                  'couponDiscountCents': '400',
                  'coins': '32',
                  'coinDiscountCents': '79',
                  'refundStatus': 'refunded',
                  'refundCents': '4021',
                  'returnedCoins': '30',
                  'couponRestored': true,
                  'compensationCents': '500',
                  'refundRef': 'refund-1',
                },
              },
              {...row('legacy'), 'myBookingStatus': 'paid'},
            ],
          },
        };
      },
    );
    for (final view in [TogetherFeedView.history, TogetherFeedView.purchases]) {
      final rows = (await repo.feed(view: view)).items;
      expect(rows.first.bookingRecordStatus, 'refunded');
      final receipt = rows.first.myReceipt!;
      expect(receipt.method, 'wechat');
      expect(receipt.paidAt, DateTime.utc(2026, 10, 3, 1, 2, 3));
      expect(receipt.paidMinor, 4521);
      expect(receipt.couponName, '活动券');
      expect(receipt.couponDiscountMinor, 400);
      expect(receipt.coins, 32);
      expect(receipt.coinDiscountMinor, 79);
      expect(receipt.refundStatus, 'refunded');
      expect(receipt.refundMinor, 4021);
      expect(receipt.returnedCoins, 30);
      expect(receipt.couponRestored, isTrue);
      expect(receipt.compensationMinor, 500);
      expect(receipt.refundRef, 'refund-1');
      expect(rows.last.myReceipt, isNull);
      expect(rows.last.bookingRecordStatus, 'paid');
    }
  });
  test('package quantities belong to the event and checkout has its own data', () async {
    const package = {
      'names': {'zh-CN': '果饮套餐', 'en': 'Juice set'},
      'description': {'zh-CN': '橙汁两瓶', 'en': 'Two bottles of orange juice'},
      'count': 2,
    };
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (id, params, _) async {
        if (id == 'K261004001986') {
          return {
            'result': {
              'item': {
                ...row('party'),
                'packageInfo': package,
                'eligibility': {
                  'eligible': true,
                  'reasons': [],
                  'payableCents': '15000',
                },
              },
            },
          };
        }
        expect(id, 'K261004001988');
        return {
          'result': {
            'bookingRef': 'order',
            'partyRef': 'party',
            'status': 'pending',
            'packageInfo': {...package, 'count': 3},
            'quote': {
              'currency': 'CNY',
              'basePriceCents': '15000',
              'ageSurchargeCents': '0',
              'payableCents': '15000',
            },
          },
        };
      },
    );
    final detail = await repo.detail('party');
    expect(detail.packageInfo!.summary('en'), contains('Two bottles of orange juice'));
    expect(detail.packageInfo!.summary('zh-CN'), '果饮套餐 × 2 份（全场共享）\n橙汁两瓶');
    final order = await repo.prepareBooking('party', requestRef: 'stable');
    expect(order.packageInfo!.summary('zh-TW'), '果饮套餐 × 3 份（全場共享）\n橙汁两瓶');
    expect(order.payableMinor, 15000);
  });

  test('signed collaborator position is visible before payment; merchant position stays private', () async {
    for (final kind in ['official', 'collaborator']) {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (_, _, _) async => {
          'result': {
            'item': {
              ...row('position'),
              'publisherType': kind,
              'assignedTable': 'V8',
              'confirmedCount': 4,
              'eligibility': {
                'eligible': true,
                'reasons': [],
                'payableCents': '15000',
              },
            },
          },
        },
      );
      final party = await repo.detail('position');
      expect(party.assignedTable, kind == 'collaborator' ? 'V8' : null);
      expect(party.participantCount, 4);
      expect(party.collaboratorHost, kind == 'collaborator');
      expect(party.packageInfo, isNull);
      expect(party.hasAdmissionTicket, false);
      expect(party.hasAssignedTable, false);
    }
  });
  test('saved participation rules are visible without overriding server eligibility', () async {
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (_, _, _) async => {
        'result': {
          'item': {
            ...row('rules'),
            'eligibilityRules': {
              'minAge': 18,
              'maxAge': 30,
              'overageCentsPerYear': '1000',
              'minimumMaleScore': 80,
              'minimumFemaleScore': 85.5,
              'excludedStarSigns': ['双鱼座'],
            },
            'eligibility': {
              'eligible': false,
              'reasons': ['不符合本场星座要求'],
              'payableCents': null,
            },
          },
        },
      },
    );
    final party = await repo.detail('rules');
    expect(party.storeLogo, 'https://example.test/store-logo.png');
    expect(party.rules, contains('18—30周岁'));
    expect(party.rules, contains('超龄每岁加¥10.00'));
    expect(party.rules, contains('男士颜值80分起'));
    expect(party.rules, contains('女士颜值85.5分起'));
    expect(party.rules, contains('不接受双鱼座'));
    expect(party.eligible, false);
    expect(party.personalPriceMinor, isNull);
  });
  test(
    'redeemed ticket preserves assigned table without issuing another code',
    () async {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (id, p, _) async {
          expect(id, 'K261004001989');
          expect(p, {'partyRef': 'a', 'ticketPage': true});
          return {
            'result': {
              'partyRef': 'a',
              'ticketNumber': 'booking-a',
              'item': {
                ...row('a'),
                'myBookingStatus': 'paid',
                'myBookingRef': 'booking-a',
                'ticketNumber': 'booking-a',
                'assignedTable': 'V15',
                'admissionUsed': true,
                'eligibility': {
                  'eligible': true,
                  'reasons': [],
                  'payableCents': '15000',
                },
              },
            },
          };
        },
      );
      final ticket = await repo.admission('a');
      expect(ticket.admissionUsed, true);
      expect(ticket.assignedTable, 'V15');
      expect(ticket.ticketNumber, 'booking-a');
      expect(ticket.admissionCode, isNull);
    },
  );
  test('ticket page keeps the booking identity without issuing in inactive states', () async {
    for (final state in ['upcoming', 'cancelled', 'ended', 'refunded', 'status', 'unavailable']) {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (id, p, _) async {
          expect(id, 'K261004001989');
          expect(p, {'partyRef': 'a', 'ticketPage': true, if (state == 'status') 'statusOnly': true});
          return {
            'result': {
              'partyRef': 'a',
              'ticketNumber': 'booking-a',
              'item': {
                ...row('a'),
                'myBookingRef': 'booking-a',
                'myBookingStatus': state == 'refunded' ? 'refunded' : 'paid',
                'admissionUnavailable': state == 'unavailable',
                'partyStatus': ['cancelled', 'ended'].contains(state) ? state : 'published',
              },
            },
          };
        },
      );
      final party = await repo.admission('a', statusOnly: state == 'status');
      expect(party.ticketNumber, 'booking-a');
      expect(party.admissionCode, isNull);
      expect(party.activityCancelled, state == 'cancelled');
      expect(party.hasEnded, state == 'ended');
      expect(party.admissionUnavailable, state == 'unavailable');
      expect(party.hasActiveTicket, ['upcoming', 'status', 'unavailable'].contains(state));
    }
  });
  test('admission requires paid booking and validates scoped unexpired server code', () async {
    for (final mode in [
      'ok',
      'pending',
      'scope',
      'wrongBooking',
      'expired',
      'code',
      'session',
    ]) {
      var current = session;
      var issueCalls = 0;
      final repo = SecureTogetherPlayRepository(
        readSession: () async => current,
        request: (id, p, _) async {
          expect(id, 'K261004001989');
          expect(p, {'partyRef': 'a', 'ticketPage': true});
          issueCalls++;
          if (mode == 'session') current = {...session, 'sessionId': 'changed'};
          return {
            'result': {
              'partyRef': mode == 'scope' ? 'other' : 'a',
              'ticketNumber': 'booking-a',
              'item': {
                ...row('a'),
                'startsAt': DateTime.now().toUtc().subtract(const Duration(hours: 1)).toIso8601String(),
                'endsAt': DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
                'myBookingStatus': mode == 'pending' ? 'pending' : 'paid',
                'myBookingRef': mode == 'wrongBooking' ? 'other' : 'booking-a',
              },
              'admissionCode': mode == 'code'
                  ? 'invented'
                  : 'KCTICKET1:${List.filled(43, 'a').join()}',
              'expiresAt': DateTime.now()
                  .toUtc()
                  .add(Duration(minutes: mode == 'expired' ? -1 : 5))
                  .toIso8601String(),
            },
          };
        },
      );
      if (mode == 'ok') {
        final ticket = await repo.admission('a');
        expect(ticket.ticketNumber, 'booking-a');
        expect(ticket.admissionCode, startsWith('KCTICKET1:'));
        expect(ticket.admissionExpiresAt, isNotNull);
        expect(ticket.storeName, '门店');
      } else {
        await expectLater(repo.admission('a'), throwsA(anything));
      }
      expect(issueCalls, 1);
    }
  });
  test(
    'booking uses stable request and validates authoritative amount and scope',
    () async {
      for (final mode in ['ok', 'amount', 'scope']) {
        final calls = <Map<String, dynamic>>[];
        final repo = SecureTogetherPlayRepository(
          readSession: () async => session,
          request: (id, p, _) async {
            expect(id, 'K261004001988');
            calls.add(p);
            return {
              'result': {
                'bookingRef': 'booking-test',
                'partyRef': mode == 'scope' ? 'other' : 'a',
                'status': 'pending',
                'quote': {
                  'currency': 'CNY',
                  'basePriceCents': '15000',
                  'ageSurchargeCents': '1000',
                  'payableCents': mode == 'amount' ? '1' : '16000',
                },
              },
            };
          },
        );
        if (mode == 'ok') {
          final booking = await repo.prepareBooking('a', requestRef: 'stable');
          final retry = await repo.prepareBooking('a', requestRef: 'stable');
          expect(booking.status, 'pending');
          expect(booking.payableMinor, 16000);
          expect(retry.ref, booking.ref);
          expect(calls[0], calls[1]);
        } else {
          await expectLater(
            repo.prepareBooking('a', requestRef: 'stable'),
            throwsA(anything),
          );
        }
      }
    },
  );
  test('checkout refresh is scoped to the store and recalculates the discounted gift cap', () async {
    const booking = TogetherBooking(
      ref: 'booking',
      partyRef: 'party',
      status: 'pending',
      basePriceMinor: 10000,
      ageSurchargeMinor: 0,
      payableMinor: 10000,
    );
    final repo = SecureTogetherPlayRepository(
      readSession: () async => session,
      request: (id, p, _) async {
        expect(id, 'K261004001992');
        expect(p, {'bookingRef': 'booking'});
        return {
          'result': {
            'bookingRef': 'booking',
            'storeRef': 'store',
            'items': [],
            'coins': '10',
            'allowCoins': true,
            'platformCashCents': '100',
            'storePrincipalCents': '1000',
            'storeGiftCents': '1500',
            'giftLimitBps': 2000,
            'storeEnabled': true,
            'platformEnabled': true,
            'wechatEnabled': false,
          },
        };
      },
    );
    final page = await repo.checkoutOptions(booking, 'store');
    expect(page.availableStoreMinor(10000), 2500);
    expect(page.availableStoreMinor(4999), 1999);
    await expectLater(
      repo.checkoutOptions(booking, 'other'),
      throwsA(anything),
    );
  });
  test(
    'booking state and paid count control action without fabricated QR',
    () async {
      for (final state in [null, 'pending', 'paying', 'paid', 'refunded']) {
        final repo = SecureTogetherPlayRepository(
          readSession: () async => session,
          request: (_, p, _) async => {
            'result': {
              'item': {
                ...row('a'),
                'myBookingStatus': state,
                if (state == 'paid') 'myPayableCents': '0',
                'confirmedCount': 10,
                'eligibility': {
                  'eligible': true,
                  'reasons': [],
                  'payableCents': '15000',
                },
              },
            },
          },
        );
        final party = await repo.detail('a');
        expect(party.participantCount, 10);
        if (state == 'paid') expect(party.personalQuoteLabel, '免费参加');
        expect(
          party.actionLabel,
          state == null
              ? '已满员'
              : state == 'pending' || state == 'paying'
              ? '继续支付'
              : state == 'paid'
              ? '入场码'
              : '已取消',
        );
        expect(party.admissionCode, isNull);
        expect(party.participants, isEmpty);
      }
    },
  );
  test(
    'pages by venue date at midnight and never invents paid tickets',
    () async {
      final calls = <Map<String, dynamic>>[];
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (id, p, _) async {
          expect(id, 'K261004001985');
          calls.add(p);
          return {
            'result': {
              'cityCode': p['cityCode'],
              'startsFrom': p['startsFrom'],
              'startsBefore': p['startsBefore'],
              'items': [row(p['after'] == null ? 'a' : 'b')],
              'next': p['after'] == null ? 'a' : null,
            },
          };
        },
      );
      final items = await repo.list(
        cityCode: '430200',
        date: DateTime(2030, 1, 2),
      );
      expect(calls.first['startsFrom'], '2030-01-01T16:00:00.000Z');
      expect(calls.last['after'], 'a');
      expect(items.map((p) => p.ref), ['a', 'b']);
      expect(items.first.startsAt, DateTime(2030, 1, 2));
      expect(items.first.hasAdmissionTicket, false);
      expect(items.first.admissionCode, isNull);
    },
  );
  test('rejects foreign date or city and repeated pagination', () async {
    for (final mode in ['date', 'city', 'cursor']) {
      final repo = SecureTogetherPlayRepository(
        readSession: () async => session,
        request: (_, p, _) async {
          final r = row('a');
          if (mode == 'date') r['startsAt'] = '2030-01-01T15:59:00.000Z';
          if (mode == 'city') r['cityCode'] = '430100';
          return {
            'result': {
              'cityCode': p['cityCode'],
              'startsFrom': p['startsFrom'],
              'startsBefore': p['startsBefore'],
              'items': [r],
              'next': mode == 'cursor' ? 'a' : null,
            },
          };
        },
      );
      await expectLater(
        repo.list(cityCode: '430200', date: DateTime(2030, 1, 2)),
        throwsA(anything),
      );
    }
  });
  test(
    'detail maps personal price and rejects changed session or wrong activity',
    () async {
      for (final mode in ['ok', 'session', 'ref', 'missing', 'amount']) {
        var current = session;
        final repo = SecureTogetherPlayRepository(
          readSession: () async => current,
          request: (id, p, _) async {
            expect(id, 'K261004001986');
            if (mode == 'session') {
              current = {...session, 'sessionId': 'changed'};
            }
            return {
              'result': {
                'item': {
                  ...row(mode == 'ref' ? 'other' : 'a'),
                  if (mode != 'missing')
                    'eligibility': {
                      'eligible': true,
                      'reasons': [],
                      'basePriceCents': '3000',
                      'ageSurchargeCents': mode == 'amount' ? '2100' : '2000',
                      'payableCents': '5000',
                    },
                },
              },
            };
          },
        );
        if (mode == 'ok') {
          final party = await repo.detail('a');
          expect(party.personalBasePriceMinor, 3000);
          expect(party.ageSurchargeMinor, 2000);
          expect(party.personalPriceMinor, 5000);
          expect(party.personalQuoteLabel, '¥50.00');
          expect(party.eligible, true);
        } else {
          await expectLater(repo.detail('a'), throwsA(anything));
        }
      }
    },
  );
}
