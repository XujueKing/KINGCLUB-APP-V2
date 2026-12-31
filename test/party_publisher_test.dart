import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_switch.dart';
import 'package:kingclub/src/features/club/data/secure_together_publication.dart';
import 'package:kingclub/src/features/club/data/together_party_draft.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/data/together_store.dart';
import 'package:kingclub/src/features/club/presentation/party_publisher_page.dart';

import 'package:kingclub/src/features/club/presentation/merchant_kits.dart';

void main() {
  test('activity must fit the contract and may last exactly 24 hours', () {
    final first = DateTime.utc(2027, 1, 1);
    final last = first.add(const Duration(days: 2));
    final now = first.subtract(const Duration(days: 1));
    final schedule = TogetherPartySchedule(
      contractStartsAt: first,
      contractEndsAt: last,
    );
    const minute = Duration(minutes: 1);
    final middle = first.add(const Duration(days: 1));
    expect(schedule.validate(first, middle, now), isNull);
    expect(schedule.validate(middle, last, now), isNull);
    expect(schedule.validate(first.subtract(minute), first, now), isNotNull);
    expect(schedule.validate(last, last.add(minute), now), isNotNull);
    expect(schedule.validate(first, middle.add(minute), now), '单场活动最长24小时');
    expect(schedule.validate(first, middle, first), isNotNull);
  });

  final session = <String, dynamic>{
    'account': {'userAccount': 'publisher-test'},
    'sessionId': 's',
    'apiKeyId': 'k',
    'apiKey': 'test-secret',
  };
  testWidgets(
    'new listed kit returns its server reference directly to publication',
    (t) async {
      final calls = <Map>[];
      final service = SecureTogetherPublication(
        readSession: () async => session,
        request: (id, params, _) async {
          expect(id, 'K261004001987');
          final manage = params['manage'] as Map;
          calls.add(manage);
          return {
            'result': {
              'storeRef': 'store-test',
              'legacy': [],
              'saved': 'kit_new',
              'items': switch (manage['action']) {
                'kitGoods' => [
                  {'ref': 'drink', 'name': 'Drink', 'spec': '330 ml'},
                ],
                'kitSave' => [
                  {
                    'ref': 'kit_new',
                    'name': 'Friday',
                    'price': 50000,
                    'listed': 1,
                    'items': [
                      {'ref': 'drink', 'name': 'Drink', 'qty': 1},
                    ],
                  },
                ],
                _ => [],
              },
            },
          };
        },
      );
      final kits = MerchantKits('store-test', 'Store', [], service);
      TogetherPackage? selected;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () async {
                  selected = (await kits.choose(c, null, false))?.value;
                },
                child: const Text('Pick'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder target) async {
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await tap(find.text('Pick'));
      await tap(find.text('Create package'));
      await t.enterText(find.byType(TextField).first, 'Friday');
      await t.enterText(find.byType(TextField).last, '500');
      await tap(find.text('Add items'));
      await tap(find.byTooltip('Add').last);
      await tap(find.text('Confirm'));
      await tap(find.text('Create package').last);
      expect(calls.last, {
        'action': 'kitSave',
        'name': 'Friday',
        'priceCents': 50000,
        'listed': true,
        'items': [
          {'ref': 'drink', 'qty': 1},
        ],
      });
      expect(selected?.ref, 'kit_new');
      expect(kits.active('kit_new')?.baseTotalMinor, 50000);
    },
  );
  Map<String, dynamic> projection(String kind) => {
    'publisherType': kind,
    'contractRef': kind == 'collaborator' ? 'contract-test' : null,
    'store': {
      'ref': 'store-test',
      'name': 'Test store',
      'cityCode': '430200',
      'cityName': 'Test city',
      'address': 'Test address',
      'logo': null,
    },
    'tables': [
      {'ref': 'v1', 'name': 'V1', 'capacity': 10},
    ],
    'packages': [
      {
        'ref': 'package',
        'names': {'zh-CN': 'Test package'},
        'baseTotalCents': '80000',
      },
    ],
    'artwork': [
      {
        'ref': 'art',
        'name': 'Test artwork',
        'url': 'https://example.test/art.webp',
        'status': 'approved',
      },
    ],
    'memberLevels': [
      {'name': 'Test level', 'minimumExperience': 751},
    ],
    if (kind == 'collaborator')
      'contract': {
        'ref': 'contract-test',
        'tableRef': 'v1',
        'startsAt': '2030-01-01T00:00:00Z',
        'endsAt': '2030-02-01T00:00:00Z',
      },
  };
  test(
    'only enabled official workspaces offer the returned Friday dates',
    () async {
      final result = projection('official')
        ..['fridayStartsAt'] = ['2030-01-04T12:00:00.000Z'];
      final service = SecureTogetherPublication(
        readSession: () async => session,
        request: (_, _, _) async => {'result': result},
      );
      Future<List<DateTime>> slots() async => (await service.workspace(
        storeRef: 'store-test',
        publisherType: 'official',
      )).fridayStartsAt;
      expect(await slots(), isEmpty);
      result['canStartWeeklyFriday'] = 1;
      expect(await slots(), [DateTime.utc(2030, 1, 4, 12)]);
      result.addAll(projection('collaborator'));
      final partner = await service.workspace(
        storeRef: 'store-test',
        publisherType: 'collaborator',
        contractRef: 'contract-test',
      );
      expect(partner.canStartWeeklyFriday, isFalse);
    },
  );

  testWidgets(
    'official AA starts as a single event and keeps its dates when toggled back',
    (t) async {
      final service = SecureTogetherPublication(
        readSession: () async => session,
        request: (id, params, _) async => id == 'K261004001987'
            ? {
                'result': {
                  'storeRef': params['storeRef'],
                  'legacy': [
                    {'ref': 'package', 'name': 'Test package', 'price': 80000},
                  ],
                  'items': [
                    {
                      'ref': 'kit_saved',
                      'name': 'Friday kit',
                      'price': 50000,
                      'listed': 1,
                      'items': [
                        {'ref': 'drink', 'name': 'Drink', 'qty': 2},
                      ],
                    },
                  ],
                },
              }
            : {
                'result': {
                  ...projection('official'),
                  'tables': [
                    for (var i = 1; i <= 9; i++)
                      {
                        'ref': 'v$i',
                        'name': 'V$i',
                        'capacity': i == 9 ? 6 : 10,
                      },
                  ],
                  'artwork': [
                    for (final ref in ['art', 'two', 'three', 'four'])
                      {
                        'ref': ref,
                        'name': ref,
                        'url': 'https://example.test/$ref.webp',
                        'status': 'approved',
                      },
                  ],
                  'canStartWeeklyFriday': true,
                  'fridayStartsAt': [
                    '2030-01-04T12:00:00.000Z',
                    '2030-01-11T12:00:00.000Z',
                  ],
                },
              },
      );
      await t.pumpWidget(
        MaterialApp(
          home: PartyPublisherPage(
            storeRef: 'store-test',
            publication: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final target = find.text(label).first;
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      expect(find.text('Event name'), findsOneWidget);
      expect(find.text('Welcome message'), findsNothing);
      expect(find.text('Save draft'), findsOneWidget);
      await tap('Choose date');
      await tap('OK');
      final dates = find.textContaining(RegExp(r'^\d{4}-\d\d-\d\d$'));
      final single = t.widget<Text>(dates).data;
      await tap('Friday AA series');
      expect(find.byType(ChoiceChip), findsNWidgets(2));
      await tap('2030-01-11');
      expect(
        t
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '2030-01-11'))
            .selected,
        isTrue,
      );
      await tap('Daily series');
      expect(find.text('Days'), findsOneWidget);
      await tap('One-off event');
      expect(t.widget<Text>(dates).data, single);
      await tap('Friday AA series');
      await t.enterText(find.widgetWithText(TextField, 'Event name'), '活动');
      await t.enterText(
        find.widgetWithText(TextField, 'Fee (¥ / guest)'),
        '99',
      );
      await tap('Next');
      expect(find.text('Select a cover'), findsOneWidget);
      final cover = find.byKey(const ValueKey('cover-art'));
      await t.ensureVisible(cover);
      await t.tap(cover);
      await t.pumpAndSettle();
      expect(find.text('Using event cover'), findsOneWidget);
      await tap('Choose from library');
      for (final ref in ['two', 'art', 'four', 'three']) {
        final tile = find.byKey(ValueKey('poster-$ref'));
        await t.ensureVisible(tile);
        await t.pumpAndSettle();
        await t.tap(tile);
        await t.pumpAndSettle();
      }
      await tap('Use selected (3)');
      expect(find.text('Posters · 3 / 3'), findsOneWidget);
      await tap('Use cover');
      expect(find.text('Using event cover'), findsOneWidget);
      await tap('Next');
      expect(find.text('活动'), findsNothing);
      expect(find.text('Fee (¥ / guest)'), findsNothing);
      expect(find.text('Capacity'), findsNothing);
      expect(find.text('Men pay'), findsNothing);
      await tap('V1');
      expect(find.text('1 table · 10 seats'), findsOneWidget);
      expect(find.text('V9'), findsNothing);
      await tap('All tables (9)');
      await tap('V9');
      await tap('Collapse');
      expect(find.text('V9'), findsOneWidget);
      expect(find.text('2 tables · 16 seats'), findsOneWidget);
      await tap('Clear');
      expect(find.text('V9'), findsNothing);
      await tap('V1');
      await tap('Age limits');
      expect(find.text('Min age'), findsOneWidget);
      await tap('Age limits');
      expect(find.text('Min age'), findsNothing);
      await tap('Package per table');
      await tap('Friday kit');
      expect(find.text('Friday kit'), findsOneWidget);
      await tap('Package per table');
      await tap('No package');
      expect(find.text('No package'), findsOneWidget);
      await tap('Package per table');
      await tap('Test package');
      expect(find.text('Test package'), findsOneWidget);
      await tap('More requirements');
      final overage = find.descendant(
        of: find.byType(ExpansionTile),
        matching: find.byType(KingSwitch),
      );
      await t.ensureVisible(overage);
      await t.tap(overage);
      await t.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, 'Extra per year (¥)'),
        findsOneWidget,
      );
      await tap('Review');
      expect(find.text('Set a maximum age for the surcharge'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('活动'), findsOneWidget);
      await tap('One-off event');
      expect(t.widget<Text>(dates).data, single);
    },
  );

  testWidgets('merchant resumes saved event after reopening the publisher', (
    t,
  ) async {
    final service = SecureTogetherPublication(
      readSession: () async => session,
      request: (_, _, _) async => {'result': projection('official')},
    );
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PartyPublisherPage(
                    storeRef: 'store-test',
                    publication: service,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    await t.enterText(
      find.widgetWithText(TextField, 'Event name'),
      'Friday party',
    );
    await t.tap(find.text('Save draft'));
    await t.pumpAndSettle();
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    expect(find.text('Friday party'), findsOneWidget);
  });

  testWidgets(
    'a host-paid party can reserve all places for women at zero price',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Map? sent;
      final service = SecureTogetherPublication(
        readSession: () async => session,
        request: (id, params, _) async {
          if (id == 'K261008002052') {
            return {'result': projection('collaborator')};
          }
          expect(id, 'K261002001984');
          sent = params['draft'] as Map;
          return {
            'result': {
              'quoteRef': 'q',
              'totalCents': '80000',
              'depositCents': '0',
              'priceCents': '0',
              'genderPricing': {'malePriceCents': '0', 'femalePriceCents': '0'},
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 15))
                  .toIso8601String(),
              'policyVersion': 'test',
            },
          };
        },
      );
      await t.pumpWidget(
        MaterialApp(
          home: PartyPublisherPage(
            storeRef: 'store-test',
            contractRef: 'contract-test',
            publication: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String label, {bool last = false}) async {
        final target = last ? find.text(label).last : find.text(label).first;
        await t.ensureVisible(target);
        await t.pump();
        await t.tap(target);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
      }

      await tap('下一步');
      await tap('我请客');
      await t.enterText(find.widgetWithText(TextField, '活动主题'), '免费交友局');
      await t.enterText(find.widgetWithText(TextField, '欢迎语'), '欢迎');
      await tap('下一步');
      await tap('请选择');
      await tap('Test package');
      await tap('下一步');
      expect(find.widgetWithText(TextField, '男士人数'), findsNothing);
      await tap('More requirements');
      expect(find.text('Allow older guests for a surcharge'), findsNothing);
      await tap('Any level');
      await tap('Test level', last: true);
      await tap('Dragon');
      await tap('Aries');
      await tap('More requirements');
      await t.ensureVisible(find.byType(KingSwitch));
      await t.tap(find.byType(KingSwitch));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, '男士人数'), '0');
      await tap('下一步');
      expect(find.textContaining('合计必须等于总人数'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, '女士人数'), '6');
      await tap('下一步');
      await tap('素材库');
      await tap('Test artwork');
      await tap('素材库', last: true);
      await tap('Test artwork');
      await tap('确认方案与发布');
      expect(sent?['feeMode'], 'host_treat');
      expect(sent?['priceCents'], '0');
      expect(sent?['allowCoins'], isFalse);
      expect(sent?['eligibilityRules'], {
        'minimumExperience': 751,
        'excludedChineseZodiacs': ['龙'],
        'excludedStarSigns': ['白羊座'],
      });
      expect(find.textContaining('会员经验751起'), findsOneWidget);
      expect(sent?['genderPricing'], {
        'maleSeats': 0,
        'femaleSeats': 6,
        'femaleBasePriceCents': '0',
      });
      expect(find.text('签约位置活动 · 无需另付押金'), findsOneWidget);
    },
  );

  testWidgets(
    'upload and refresh update only approved artwork and keep the draft',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      var reads = 0;
      final service = SecureTogetherPublication(
        readSession: () async => session,
        request: (id, params, _) async {
          if (id == 'K261004001994') {
            if (params['action'] == 'remove') {
              expect(params['artworkRef'], 'pending');
              return {
                'result': {'ref': 'pending', 'removed': true},
              };
            }
            return {
              'result': {
                'items': [
                  {
                    'ref': 'pending',
                    'status': 'pending',
                    'name': '待审图',
                    'url': 'https://example.test/art.jpg',
                  },
                ],
              },
            };
          }
          expect(id, 'K261008002052');
          expect(params['contractRef'], 'contract-test');
          final result = projection('collaborator');
          reads++;
          if (reads == 3) throw Exception('reload failed');
          (result['artwork'] as List).first['name'] = '素材$reads';
          return {'result': result};
        },
      );
      await t.pumpWidget(
        MaterialApp(
          home: PartyPublisherPage(
            storeRef: 'store-test',
            contractRef: 'contract-test',
            publication: service,
          ),
        ),
      );
      await t.pumpAndSettle();
      // Artwork thumbnails can still be loading after the picker has opened.
      Future<void> transition() async {
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        await t.pump();
      }

      Future<void> tap(String label) async {
        final target = find.text(label).first;
        await t.ensureVisible(target);
        await t.tap(target);
        await transition();
      }

      await tap('下一步');
      await tap('AA组局');
      await t.enterText(find.widgetWithText(TextField, '活动主题'), '活动');
      await t.enterText(find.widgetWithText(TextField, '欢迎语'), '欢迎');
      await tap('下一步');
      await tap('请选择');
      await tap('Test package');
      await tap('下一步');
      await t.enterText(find.widgetWithText(TextField, '每人金额（元）'), '99');
      await tap('下一步');
      await t.enterText(find.widgetWithText(TextField, '活动介绍与包含内容'), '保留这段介绍');
      await tap('自行上传');
      expect(find.text('Event artwork'), findsOneWidget);
      expect(find.text('待审图'), findsOneWidget);
      await t.tap(find.byTooltip('Delete'));
      await transition();
      await tap('Cancel');
      expect(find.text('待审图'), findsOneWidget);
      await t.tap(find.byTooltip('Delete'));
      await transition();
      await tap('Delete');
      expect(find.text('No posters yet'), findsOneWidget);
      await t.binding.handlePopRoute();
      await transition();
      expect(find.text('待审图'), findsNothing);
      await tap('素材库');
      await tap('素材2');
      await tap('刷新素材');
      expect(find.text('暂时无法读取素材，请重试'), findsOneWidget);
      await tap('刷新素材');
      await tap('素材4');
      expect(find.text('保留这段介绍'), findsOneWidget);
      await tap('素材库');
      expect(find.text('素材4'), findsOneWidget);
      expect(reads, 4);
      await t.binding.handlePopRoute();
      await transition();
      await tap('上一步');
      await tap('上一步');
      expect(find.text('V1'), findsOneWidget);
      expect(find.text('Test package'), findsOneWidget);
    },
  );
  test('one workspace supplies all publication pickers and trusted publisher payload', () async {
    for (final kind in ['official', 'collaborator']) {
      final calls = <String>[];
      final repo = SecureTogetherPublication(
        readSession: () async => session,
        request: (id, p, _) async {
          calls.add(id);
          if (id == 'K261008002052') return {'result': projection(kind)};
          expect(id, 'K261002001984');
          final draft = p['draft'] as Map;
          expect(draft['publisherType'], kind);
          expect(draft['tableRef'], kind == 'official' ? null : 'v1');
          expect(
            draft['contractRef'],
            kind == 'collaborator' ? 'contract-test' : null,
          );
          expect(draft['tablePoolRefs'], kind == 'official' ? ['v1'] : null);
          return {
            'result': {
              'quoteRef': 'q',
              'totalCents': '80000',
              'depositCents': '0',
              'priceCents': '8000',
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 15))
                  .toIso8601String(),
              'policyVersion': 'test',
            },
          };
        },
      );
      final data = await repo.workspace(
        storeRef: 'store-test',
        publisherType: kind,
        contractRef: kind == 'collaborator' ? 'contract-test' : null,
      );
      expect((await data.list(cityCode: '430200')).single.ref, 'store-test');
      expect(await data.tables(storeRef: 'other-store'), isEmpty);
      expect((await data.tables(storeRef: 'store-test')).single.name, 'V1');
      expect(calls, ['K261008002052']);
      final quote = await repo.quote(
        TogetherPartyDraft(
          theme: 'Test activity',
          cityCode: '430200',
          store: data.store,
          table: data.tablesList.single,
          package: data.packages.single,
          place: 'Test address',
          startsAt: DateTime(2030, 1, 2),
          endsAt: DateTime(2030, 1, 2, 3),
          capacity: 10,
          feeMode: TogetherFeeMode.aa,
          priceMinor: 8000,
          totalCostMinor: 80000,
          description: 'Test',
          background: data.artwork.single,
          poster: data.artwork.single,
          official: kind == 'official',
          contractRef: kind == 'collaborator' ? 'contract-test' : null,
        ),
        requestRef: 'request-test',
      );
      expect(quote.depositCents, '0');
      expect(calls.length, 2);
    }
  });
  test('workspace rejects cross-store, cross-contract, unapproved artwork and changed login', () async {
    for (final fault in ['store', 'contract', 'artwork', 'session']) {
      var current = session;
      final repo = SecureTogetherPublication(
        readSession: () async => current,
        request: (_, _, _) async {
          final data = projection('collaborator');
          if (fault == 'store') (data['store'] as Map)['ref'] = 'other';
          if (fault == 'contract') {
            (data['contract'] as Map)['tableRef'] = 'other';
          }
          if (fault == 'artwork') {
            (data['artwork'] as List).first['status'] = 'pending';
          }
          if (fault == 'session') {
            current = {...session, 'sessionId': 'changed'};
          }
          return {'result': data};
        },
      );
      await expectLater(
        repo.workspace(
          storeRef: 'store-test',
          publisherType: 'collaborator',
          contractRef: 'contract-test',
        ),
        throwsA(anything),
      );
    }
  });
  test('merchant multi-table payload and per-table package total stay aligned, excluding duplicate and foreign tables', () async {
    final source = projection('official');
    (source['tables'] as List).add({'ref': 'v2', 'name': 'V2', 'capacity': 4});
    final repo = SecureTogetherPublication(
      readSession: () async => session,
      request: (id, p, _) async {
        if (id == 'K261008002052') return {'result': source};
        final draft = p['draft'] as Map;
        expect(draft['tablePoolRefs'], ['v1', 'v2']);
        expect(draft['tableRef'], isNull);
        expect(draft['totalCents'], '160000');
        return {
          'result': {
            'quoteRef': 'q',
            'totalCents': '160000',
            'depositCents': '0',
            'priceCents': '40000',
            'expiresAt': DateTime.now()
                .add(const Duration(minutes: 15))
                .toIso8601String(),
            'policyVersion': 'test',
          },
        };
      },
    );
    final data = await repo.workspace(
      storeRef: 'store-test',
      publisherType: 'official',
    );
    TogetherPartyDraft draft(List<TogetherTable> tables, {int capacity = 14}) =>
        TogetherPartyDraft(
          theme: 'Test activity',
          cityCode: '430200',
          store: data.store,
          table: tables.first,
          tablePool: tables,
          package: data.packages.single,
          place: 'Test address',
          startsAt: DateTime(2030, 1, 2),
          endsAt: DateTime(2030, 1, 2, 3),
          capacity: capacity,
          feeMode: TogetherFeeMode.aa,
          priceMinor: 40000,
          totalCostMinor: 160000,
          description: 'Test',
          background: data.artwork.single,
          poster: data.artwork.single,
          official: true,
        );
    expect(draft(data.tablesList).validate(now: DateTime.now()), isNull);
    await repo.quote(draft(data.tablesList), requestRef: 'multi-request');
    expect(
      draft([data.tablesList.first, data.tablesList.first])
          .validate(now: DateTime.now()),
      isNotNull,
    );
    expect(
      draft([
        ...data.tablesList.take(1),
        const TogetherTable(
          ref: 'foreign',
          storeRef: 'other',
          name: 'V3',
          maximumSeats: 4,
        ),
      ]).validate(now: DateTime.now()),
      isNotNull,
    );
    expect(
      draft(data.tablesList, capacity: 15).validate(now: DateTime.now()),
      isNotNull,
    );
  });
}
