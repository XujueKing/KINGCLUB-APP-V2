import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/presentation/together_ticket_page.dart';

import 'together_play_test.dart' show fixture;

void main() {
  testWidgets('普通自动分桌已付款先出票，开场仍无桌时等门店确认', (tester) async {
    for (final unavailable in [false, true]) {
      final party = fixture(
        autoSeatHours: 24,
        state: TogetherJoinState.joined,
        admissionUnavailable: unavailable,
      ).withAdmission(number: 'ticket');
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherTicketPage(
            party: party,
            clock: () => DateTime.utc(2026, 10, unavailable ? 2 : 1, 13),
          ),
        ),
      );
      expect(find.text('ticket'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.byKey(const ValueKey('seat-night-0')), findsNothing);
      if (unavailable) {
        expect(find.text('桌位待门店确认'), findsOneWidget);
        expect(find.textContaining('预计 '), findsNothing);
      } else {
        expect(find.text('待分配'), findsOneWidget);
        expect(
          find.textContaining('2026-10-01 21:00（北京时间）统一分桌'),
          findsOneWidget,
        );
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Friday ticket keeps the event roster separate from the assigned table',
    (tester) async {
      for (final state in ['waiting', 'assigned', 'admitted']) {
        final assigned = state == 'assigned';
        final admitted = state == 'admitted';
        final party = fixture(
          weeklyFriday: true,
          state: TogetherJoinState.joined,
          admissionUsed: admitted,
          assignedTable: admitted
              ? '原桌名'
              : assigned
              ? 'V2'
              : null,
          tables: assigned || admitted
              ? const [
                  TogetherActivityTable(
                    ref: 'table',
                    name: 'V2',
                    capacity: 2,
                    maleSeats: 1,
                    femaleSeats: 1,
                    participants: [
                      TogetherParticipant(
                        name: '本人',
                        isMe: true,
                        gender: TogetherGender.male,
                        seatIndex: 0,
                      ),
                    ],
                  ),
                  TogetherActivityTable(
                    ref: 'other',
                    name: 'V3',
                    capacity: 2,
                    maleSeats: 1,
                    femaleSeats: 1,
                  ),
                ]
              : const [],
        );
        await tester.pumpWidget(
          MaterialApp(
            home: TogetherTicketPage(
              party: party,
              clock: () => DateTime.utc(2026, 10, 2, 13),
            ),
          ),
        );
        expect(
          find.text(
            admitted
                ? '原桌名'
                : assigned
                ? 'V2'
                : '待分配',
          ),
          findsOneWidget,
        );
        if (admitted) expect(find.textContaining('V2'), findsNothing);
        expect(
          find.text('我的席位 · 1 号'),
          assigned ? findsOneWidget : findsNothing,
        );
        expect(find.textContaining('V3'), findsNothing);
        expect(
          find.text('V2 · 1/2人'),
          assigned ? findsOneWidget : findsNothing,
        );
        expect(find.byKey(const ValueKey('seat-night-0')), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Beijing opening issues one code; table moves and admission only poll status',
    (tester) async {
      final opening = DateTime.utc(2026, 10, 2, 13);
      var now = opening.subtract(const Duration(seconds: 1));
      final checks = <bool>[];
      var party = fixture(
        state: TogetherJoinState.joined,
        ticketNumber: 'ticket',
        assignedTable: 'A',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherTicketPage(
            party: party,
            clock: () => now,
            reload: (ref, {required statusOnly}) async {
              checks.add(statusOnly);
              if (now.isBefore(opening) || statusOnly) return party;
              return party.withAdmission(
                number: 'ticket',
                code: 'valid',
                expiresAt: opening.add(const Duration(minutes: 5)),
              );
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.text('开场后显示入场码'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      now = opening;
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(QrImageView), findsOneWidget);
      party = fixture(
        state: TogetherJoinState.joined,
        ticketNumber: 'ticket',
        assignedTable: 'B',
      );
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('B'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      party = fixture(
        state: TogetherJoinState.joined,
        ticketNumber: 'ticket',
        admissionUsed: true,
      );
      now = now.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('已入场'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      await tester.pump(const Duration(minutes: 2));
      expect(checks, [false, false, true, true]);
    },
  );

  testWidgets('blocked table drops its code until a new table is confirmed', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 10, 2, 13);
    final ticket = fixture(state: TogetherJoinState.joined, assignedTable: 'A')
        .withAdmission(
          number: 'ticket',
          code: 'old',
          expiresAt: now.add(const Duration(minutes: 5)),
        );
    final checks = <bool>[];
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(
          party: ticket,
          initialReadComplete: true,
          clock: () => now,
          reload: (_, {required statusOnly}) async {
            checks.add(statusOnly);
            if (checks.length == 1) {
              return fixture(
                state: TogetherJoinState.joined,
                ticketNumber: 'ticket',
                assignedTable: 'A',
                admissionUnavailable: true,
              );
            }
            return fixture(
              state: TogetherJoinState.joined,
              assignedTable: 'B',
            ).withAdmission(
              number: 'ticket',
              code: 'new',
              expiresAt: now.add(const Duration(minutes: 5)),
            );
          },
        ),
      ),
    );
    expect(find.byType(QrImageView), findsOneWidget);
    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('桌位待门店确认'), findsOneWidget);
    expect(find.text('A'), findsNothing);
    expect(find.byType(QrImageView), findsNothing);
    now = now.add(const Duration(seconds: 30));
    await tester.pump(const Duration(seconds: 30));
    expect(checks, [true, false]);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('renewal failure allows retry after the original code expires', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 10, 2, 13);
    final party = fixture(state: TogetherJoinState.joined, assignedTable: 'A');
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(
          party: party,
          clock: () => now,
          reload: (_, {required statusOnly}) async {
            expect(statusOnly, isFalse);
            if (++calls == 2) throw StateError('offline');
            return party.withAdmission(
              number: 'ticket',
              code: 'qr-$calls',
              expiresAt: now.add(const Duration(seconds: 35)),
            );
          },
        ),
      ),
    );
    await tester.pump();
    now = now.add(const Duration(seconds: 20));
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('位置待确认'), findsOneWidget);
    now = now.add(const Duration(seconds: 16));
    await tester.pump(const Duration(seconds: 16));
    await tester.ensureVisible(find.text('重新加载'));
    await tester.tap(find.text('重新加载'));
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('server credential expires independently of the activity end', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 10, 3, 13);
    final party = fixture(state: TogetherJoinState.joined, day: 3)
        .withAdmission(
          number: 'booking-test',
          code: 'server-code',
          expiresAt: now.toUtc().add(const Duration(seconds: 5)),
        );
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(party: party, clock: () => now),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    now = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(QrImageView), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'selected ticket uses its own table, date, seats and credential',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final party = fixture(
        state: TogetherJoinState.joined,
        assignedTable: 'V15',
        ticketNumber: 'TEST-0002',
        admissionCode: 'TEST-ONLY-0002',
        day: 3,
        capacity: 14,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherTicketPage(
            party: party,
            clock: () => DateTime.utc(2026, 10, 3, 13),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('V15'), findsOneWidget);
      expect(find.text('2026-10-03 21:00–次日02:00（北京时间）'), findsOneWidget);
      expect(find.text('TEST-0002'), findsOneWidget);
      expect(find.text(party.theme), findsOneWidget);
      expect(find.text(party.storeName), findsOneWidget);
      expect(find.textContaining('票价'), findsNothing);
      expect(
        tester.widget<QrImageView>(find.byType(QrImageView)).semanticsLabel,
        '${party.theme}入场二维码',
      );
      for (var i = 0; i < 14; i++) {
        expect(find.byKey(ValueKey('seat-night-$i')), findsOneWidget);
      }
      expect(
        tester
            .getSize(find.byKey(const ValueKey('together-ticket-sheet')))
            .width,
        closeTo(402 * 690 / 750, .1),
      );
      expect(
        tester
            .getSize(find.byKey(const ValueKey('together-ticket-qr-frame')))
            .width,
        closeTo(402 * 440 / 750, .1),
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('入场码已遮盖'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('入场须知'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('入场须知').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unpaid, missing or used credentials do not produce a QR', (
    tester,
  ) async {
    for (final party in [
      fixture(admissionCode: 'not-paid'),
      fixture(state: TogetherJoinState.joined),
      fixture(
        state: TogetherJoinState.joined,
        admissionCode: 'used-code',
        admissionUsed: true,
      ),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherTicketPage(
            party: party,
            clock: () => DateTime.utc(2026, 10, 2, 13),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(
        find.text(party.admissionUsed ? '已入场' : '入场码暂不可用'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('overnight ticket expires while its page stays open', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 10, 2, 17, 59, 59);
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(
          party: fixture(
            state: TogetherJoinState.joined,
            admissionCode: 'ticket',
          ),
          clock: () => now,
        ),
      ),
    );
    expect(find.byType(QrImageView), findsOneWidget);
    now = DateTime.utc(2026, 10, 2, 18);
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('已过期'), findsOneWidget);
  });

  testWidgets('resume waits for verification and removes a used credential', (
    tester,
  ) async {
    final party = fixture(
      state: TogetherJoinState.joined,
      admissionCode: 'ticket',
    );
    var pending = Completer<TogetherParty>();
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(
          party: party,
          clock: () => DateTime.utc(2026, 10, 2, 13),
          reload: (_, {required statusOnly}) => pending.future,
        ),
      ),
    );
    expect(find.byType(QrImageView), findsNothing);
    pending.complete(party);
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    pending = Completer<TogetherParty>();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);
    pending.complete(
      fixture(
        state: TogetherJoinState.joined,
        admissionCode: 'ticket',
        admissionUsed: true,
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('已入场'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
  });

  testWidgets('periodic verification observes cancellation', (tester) async {
    final party = fixture(
      state: TogetherJoinState.joined,
      admissionCode: 'ticket',
    );
    var updated = party;
    await tester.pumpWidget(
      MaterialApp(
        home: TogetherTicketPage(
          party: party,
          clock: () => DateTime.utc(2026, 10, 2, 13),
          reload: (_, {required statusOnly}) async => updated,
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
    updated = fixture(
      state: TogetherJoinState.cancelled,
      activityCancelled: true,
      weeklyFriday: false,
      bookingStatus: 'paid',
      admissionCode: 'ticket',
    );
    await tester.pump(const Duration(seconds: 30));
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('Refund pending'), findsOneWidget);
    expect(find.textContaining('Purchase history'), findsOneWidget);
    expect(find.text('Refunded'), findsNothing);
  });

  testWidgets(
    'wrong ticket and failed refresh stay hidden until retry succeeds',
    (tester) async {
      final party = fixture(
        state: TogetherJoinState.joined,
        admissionCode: 'ticket',
      );
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherTicketPage(
            party: party,
            clock: () => DateTime.utc(2026, 10, 2, 13),
            reload: (_, {required statusOnly}) async {
              attempts++;
              if (attempts == 1) {
                return fixture(
                  ref: 'other',
                  state: TogetherJoinState.joined,
                  admissionCode: 'wrong',
                );
              }
              if (attempts == 2) throw StateError('offline');
              return party;
            },
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(QrImageView), findsNothing);
      await tester.ensureVisible(find.text('重新加载'));
      await tester.tap(find.text('重新加载'));
      await tester.pump();
      expect(find.byType(QrImageView), findsNothing);
      await tester.tap(find.text('重新加载'));
      await tester.pump();
      expect(find.byType(QrImageView), findsOneWidget);
    },
  );
}
