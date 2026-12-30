import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/features/auth/domain/auth_repository.dart';
import 'package:kingclub/src/features/club/data/secure_together_publication.dart';
import 'package:kingclub/src/features/club/data/together_party_draft.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/data/together_store.dart';
import 'package:kingclub/src/features/club/presentation/reservation_components.dart';
import 'package:kingclub/src/features/club/presentation/together_publish_confirmation_page.dart';

void main() {
  for (final publisher in [
    'personal',
    'disabled',
    'official',
    'collaborator',
    'friday',
    'daily',
  ]) {
    testWidgets(
      'publishes with correct deposit and stable retries for $publisher',
      (tester) async {
        final weekly = publisher == 'friday';
        final daily = publisher == 'daily';
        final hours = daily
            ? 24
            : publisher == 'official'
            ? 168
            : null;
        final official = publisher == 'official' || weekly || daily;
        final backed = official || publisher == 'collaborator';
        final expires = DateTime.now().toUtc().add(const Duration(minutes: 10));
        final calls = <Map<String, dynamic>>[];
        final session = <String, dynamic>{
          'account': {'userAccount': 'member'},
          'sessionId': 'session',
          'apiKeyId': 'key',
          'apiKey': 'test-key',
        };
        final service = SecureTogetherPublication(
          readSession: () async => session,
          request: (id, p, _) async {
            if (id == 'K261002001984') {
              final payload = p['draft'] as Map;
              expect(
                payload['publisherType'],
                official ? 'official' : publisher,
              );
              if (weekly) {
                expect(payload['weeklyFriday'], isTrue);
                expect(payload['startsAt'], '2030-01-11T12:00:00.000Z');
                expect(payload['endsAt'], '2030-01-11T18:00:00.000Z');
              } else {
                expect(payload.containsKey('weeklyFriday'), isFalse);
              }
              if (daily) {
                expect(payload['dailyCount'], 3);
                expect(payload['totalCents'], '100000');
              }
              if (hours != null) {
                expect(payload['autoSeatHours'], hours);
              } else {
                expect(payload.containsKey('autoSeatHours'), isFalse);
              }
              return {
                'result': {
                  'quoteRef': 'quote',
                  if (daily) 'dailyCount': 3,
                  if (hours != null &&
                      payload['requestRef'] != 'missing-seat-echo')
                    'autoSeatHours': hours,
                  'totalCents': '100000',
                  'depositCents': backed ? '0' : '100000',
                  'priceCents': '15000',
                  'genderPricing': {
                    'malePriceCents': '15000',
                    'femalePriceCents': '5000',
                  },
                  'expiresAt': expires.toIso8601String(),
                  'policyVersion': 'v1',
                },
              };
            }
            expect(id, 'K261002001982');
            calls.add(p);
            if (calls.length == 1) throw Exception('lost response');
            return {
              'result': {
                'partyRef': 'published-party',
                if (daily) ...{
                  'dailyCount': 3,
                  'partyRefs': [
                    'published-party',
                    'second-party',
                    'last-party',
                  ],
                },
                'frozenCents': backed ? '0' : '100000',
              },
            };
          },
        );
        const artwork = TogetherArtwork(
          ref: 'art',
          name: '海报',
          url: 'https://example.test/art.png',
          status: TogetherArtworkStatus.approved,
        );
        final store = TogetherStore(
          ref: 'store',
          name: '门店',
          cityCode: '430200',
          address: '地址',
          personalPartyEnabled: publisher == 'personal',
        );
        const table = TogetherTable(
          ref: 'booth',
          storeRef: 'store',
          name: 'A01',
          maximumSeats: 10,
        );
        final draft = TogetherPartyDraft(
          official: official,
          weeklyFriday: weekly,
          dailyCount: daily ? 3 : 1,
          autoSeatHours: hours,
          tablePool: official ? const [table] : const [],
          contractRef: publisher == 'collaborator' ? 'contract' : null,
          table: official ? null : table,
          theme: '活动',
          cityCode: '430200',
          store: store,
          place: '地点',
          startsAt: weekly
              ? DateTime.utc(2030, 1, 11, 12)
              : daily
              ? DateTime.utc(2030, 1, 30, 12)
              : DateTime.now().add(const Duration(days: 3)),
          endsAt: weekly
              ? DateTime.utc(2030, 1, 11, 18)
              : daily
              ? DateTime.utc(2030, 1, 30, 18)
              : DateTime.now().add(const Duration(days: 3, hours: 4)),
          capacity: 10,
          feeMode: TogetherFeeMode.aa,
          priceMinor: 15000,
          totalCostMinor: 100000,
          description: '说明',
          background: artwork,
          poster: artwork,
          package: const TogetherPackage(
            ref: 'package',
            storeRef: 'store',
            name: '套餐',
            baseTotalMinor: 100000,
          ),
        );
        if (daily) {
          await expectLater(
            service.quote(draft, requestRef: 'missing-seat-echo'),
            throwsA(
              isA<AuthFailure>().having(
                (e) => e.code,
                'code',
                'TOGETHER_RESPONSE_INVALID',
              ),
            ),
          );
        }
        String? published;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  child: const Text('发布'),
                  onPressed: () async {
                    published = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => TogetherPublishConfirmationPage(
                          draft: draft,
                          publication: service,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('发布'));
        await tester.pumpAndSettle();
        if (publisher == 'disabled') {
          expect(find.textContaining('该店未开通个人组局'), findsOneWidget);
          expect(find.byType(Checkbox), findsNothing);
          expect(calls, isEmpty);
          return;
        }
        if (daily) {
          expect(find.text('3 days · 3 sessions'), findsOneWidget);
          expect(
            find.text('2030-01-30 20:00\n→ 2030-01-31 02:00'),
            findsOneWidget,
          );
          expect(
            find.text('2030-02-01 20:00\n→ 2030-02-02 02:00'),
            findsOneWidget,
          );
          expect(find.text('Base cost per session'), findsOneWidget);
          expect(find.text('24 h before each session'), findsOneWidget);
          expect(find.text('2030-01-29 20:00'), findsOneWidget);
          expect(find.text('2030-01-31 20:00'), findsOneWidget);
        } else {
          expect(
            find.text(
              weekly ? '2030-01-11 20:00' : reservationDate(draft.startsAt),
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              weekly ? '2030-01-12 02:00' : reservationDate(draft.endsAt),
            ),
            findsOneWidget,
          );
        }
        expect(
          find.text(publisher == 'collaborator' ? '签约位置' : '预留位置'),
          findsOneWidget,
        );
        expect(find.text('A01'), findsOneWidget);
        if (publisher == 'official') {
          expect(find.text('Seat immediately at signup'), findsOneWidget);
        }
        if (hours == null) expect(find.text('Auto seating'), findsNothing);
        expect(find.text('10 人'), findsOneWidget);
        expect(find.text('套餐 × 1'), findsOneWidget);
        expect(find.text('¥1,000.00'), findsOneWidget);
        expect(
          find.textContaining(
            weekly || daily
                ? TogetherPartySchedule.beijingTime(expires)
                : reservationDate(expires),
          ),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          find.text('男士 ¥150.00 / 位 · 女士 ¥50.00 / 位'),
          160,
        );
        expect(
          find.text(switch (publisher) {
            'official' || 'friday' || 'daily' => '商家官方活动 · 无需押金',
            'collaborator' => '签约位置活动 · 无需另付押金',
            _ => '冻结 APP 余额 ¥1,000.00',
          }),
          findsOneWidget,
        );
        expect(find.text('男士 ¥150.00 / 位 · 女士 ¥50.00 / 位'), findsOneWidget);
        await tester.scrollUntilVisible(find.byType(Checkbox), 200);
        await tester.pumpAndSettle();
        if (weekly) {
          expect(find.textContaining('Thursday at 12:00'), findsOneWidget);
          expect(find.textContaining('48小时'), findsNothing);
        } else if (daily) {
          expect(find.textContaining('stops the entire batch'), findsOneWidget);
          expect(find.text('Publish 3 sessions'), findsOneWidget);
        } else if (!backed) {
          expect(
            find.textContaining('Contact the venue staff'),
            findsOneWidget,
          );
          expect(find.textContaining('20%'), findsNothing);
          expect(
            find.textContaining('pending settlement confirmation'),
            findsOneWidget,
          );
        }
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        expect(calls, isEmpty);
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(published, isNull);
        expect(calls.length, 1);
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.tap(find.byType(FilledButton));
        await tester.pumpAndSettle();
        expect(calls[0], calls[1]);
        if (!backed) {
          expect(find.text('Deposit held'), findsOneWidget);
        }
        expect(published, isNull);
        expect(find.text('发布成功'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('published-party'),
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('published-party'), findsOneWidget);
        final details = find.text(daily ? 'View first session' : '查看活动');
        await tester.scrollUntilVisible(
          details,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        expect(details, findsOneWidget);
        if (daily) {
          expect(find.text('First session ID'), findsOneWidget);
          expect(find.textContaining('3 sessions published'), findsOneWidget);
          expect(find.text('Manage Friday schedule'), findsNothing);
        }
        expect(find.byType(Checkbox), findsNothing);
        if (official) {
          await tester.scrollUntilVisible(
            find.text('完成'),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          if (weekly) {
            expect(find.text('Manage Friday schedule'), findsOneWidget);
          }
          await tester.tap(find.text('完成'));
        } else {
          await tester.binding.handlePopRoute();
        }
        await tester.pumpAndSettle();
        expect(published, 'published-party');
      },
    );
  }
}
