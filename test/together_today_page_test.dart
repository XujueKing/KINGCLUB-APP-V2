import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kingclub/src/core/design_system/king_localizations.dart';
import 'package:kingclub/src/core/design_system/king_theme.dart';
import 'package:kingclub/src/features/club/data/friday_invitation_review_bookings.dart';
import 'package:kingclub/src/features/club/data/secure_together_play_repository.dart';
import 'package:kingclub/src/features/club/data/together_feed.dart';
import 'package:kingclub/src/features/club/data/together_hosted.dart';
import 'package:kingclub/src/features/club/data/together_activity_invite.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_content.dart';
import 'package:kingclub/src/features/club/data/together_play.dart';
import 'package:kingclub/src/features/club/data/together_read_history.dart';
import 'package:kingclub/src/features/club/presentation/member_activity_records_page.dart';
import 'package:kingclub/src/features/club/presentation/together_today_page.dart';
import 'package:kingclub/src/features/club/presentation/together_hosted_page.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_page.dart';
import 'package:kingclub/src/features/club/presentation/together_artwork_contrast.dart';
import 'package:kingclub/src/features/club/presentation/together_invitation_review.dart';
import 'package:kingclub/src/features/club/presentation/together_play_page.dart';
import 'package:kingclub/src/features/club/presentation/together_activity_action.dart';
import 'package:kingclub/src/features/club/presentation/together_seat_cards.dart';
import 'package:kingclub/src/features/commerce/presentation/member_orders_page.dart';

import 'together_play_test.dart' as old;

class Feed implements TogetherPlayRepository, TogetherFeedRepository {
  final calls = <TogetherFeedView>[];
  final filters = <String?>[];
  bool failDetail = false;
  bool includeOther = false;
  bool compact = false;
  bool ended = false;
  String? cardPublisher;
  int detailCalls = 0;
  final sessions = <String, TogetherParty>{};
  @override
  Future<TogetherFeedPage> feed({
    required TogetherFeedView view,
    String? cityCode,
    String? storeRef,
    DateTime? date,
    String? after,
  }) async {
    calls.add(view);
    filters.add(storeRef);
    return TogetherFeedPage([
      sessions['future'] ??
          old.fixture(
            ref: 'future',
            day: 30,
            merchantHost: false,
            state: ended
                ? TogetherJoinState.closed
                : TogetherJoinState.available,
            cardLayout: compact ? 'compact' : 'editorial',
            cardPublisher: cardPublisher,
          ),
      if (includeOther) old.fixture(ref: 'other', day: 30, merchantHost: false),
    ], null);
  }

  @override
  Future<TogetherParty> detail(String ref) async {
    detailCalls++;
    if (sessions.containsKey(ref)) return sessions[ref]!;
    if (failDetail) throw StateError('offline');
    return old.fixture(
      ref: ref,
      day: 30,
      merchantHost: false,
      state: ended ? TogetherJoinState.closed : TogetherJoinState.available,
      cardLayout: compact ? 'compact' : 'editorial',
      cardPublisher: cardPublisher,
    );
  }

  @override
  Future<List<TogetherParty>> list({
    required String cityCode,
    required DateTime date,
  }) => throw StateError('daily path must stay unused');
}

class HostedFeed extends Feed implements TogetherHostedRepository {
  final hostedCalls = <String?>[];
  final depositCalls = <(String, String?)>[];
  HostedParty _party(
    String ref,
    String publisher,
    String status, [
    HostDeposit? deposit,
  ]) => HostedParty(
    ref: ref,
    theme: ref,
    storeName: '湖南工大店',
    publisherType: publisher,
    status: status,
    startsAt: DateTime(2027, 1, 1, 20),
    endsAt: DateTime(2027, 1, 2, 2),
    capacity: 10,
    paidCount: 6,
    admittedCount: 4,
    deposit: deposit,
  );

  late final personal = _party(
    '个人场',
    'personal',
    'published',
    const HostDeposit(
      totalCents: 12000,
      remainingCents: 0,
      releasedCents: 12000,
    ),
  );

  @override
  Future<({List<HostedParty> items, String? next})> hosted({
    String? after,
  }) async {
    hostedCalls.add(after);
    if (after != null) {
      return (
        items: [
          _party('空场', 'personal', 'cancelled'),
          _party(
            '待结算场',
            'personal',
            'ended',
            const HostDeposit(
              totalCents: 12000,
              remainingCents: 7500,
              releasedCents: 4500,
            ),
          ),
        ],
        next: null,
      );
    }
    return (
      items: [
        personal,
        _party('官方场', 'official', 'scheduled'),
        _party('签约场', 'collaborator', 'ended'),
      ],
      next: 'cursor',
    );
  }

  @override
  Future<({HostedParty party, List<DepositEntry> entries, String? next})>
  depositHistory(String partyRef, {String? after}) async {
    depositCalls.add((partyRef, after));
    return (
      party: personal,
      entries: [
        if (after == null)
          DepositEntry(
            kind: 'paid_release',
            paidCents: 5000,
            amountCents: 0,
            createdAt: DateTime(2027, 1, 2, 1),
          )
        else
          DepositEntry(
            kind: 'freeze',
            paidCents: 0,
            amountCents: 12000,
            createdAt: DateTime(2026, 12, 1),
          ),
      ],
      next: after == null ? 'entry' : null,
    );
  }
}

class BookingFeed implements TogetherFeedRepository {
  final views = <TogetherFeedView>[];

  @override
  Future<TogetherFeedPage> feed({
    required TogetherFeedView view,
    String? cityCode,
    String? storeRef,
    DateTime? date,
    String? after,
  }) async {
    views.add(view);
    return TogetherFeedPage([
      for (final item in [
        ('paid-booking', 'Paid event', 'paid', 9900),
        ('free-booking', 'Free event', 'paid', 0),
        ('pending-booking', 'Unpaid event', 'pending', 9900),
        ('refunded-booking', 'Refunded event', 'refunded', 9900),
      ])
        old.fixture(
          ref: item.$1,
          theme: item.$2,
          bookingRef: item.$1,
          bookingStatus: item.$3,
          bookingPayableMinor: item.$4,
          posterUrl: 'assets/legacy/home/legacy_poster_party.webp',
        ),
    ], null);
  }
}

Future<void> mount(
  WidgetTester tester,
  Feed repo, {
  Future<void> Function(TogetherParty)? join,
  Future<void> Function(TogetherParty)? admission,
}) async {
  await tester.binding.setSurfaceSize(const Size(402, 874));
  await tester.pumpWidget(
    MaterialApp(
      theme: KingTheme.dark,
      locale: kingSupportedLocales.first,
      supportedLocales: kingSupportedLocales,
      localizationsDelegates: kingLocalizationDelegates,
      home: TogetherTodayPage(
        repository: repo,
        stores: old.Stores(),
        cityCode: '430200',
        cityName: '株洲市',
        account: 'member-test',
        readHistory: TogetherReadHistory('member-test'),
        onHome: () {},
        onSelectCity: () {},
        onAdmission: admission ?? (_) async {},
        onJoin: join ?? (_) async {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('theme activities share the layout with their own content', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final (ref, theme, intro, rules, member) in [
      ('music', '周五卡颜音乐局', '现场乐队与点歌', '请在演出开始前签到', '音乐局会员'),
      ('halloween', '万圣节交友奇遇夜', '装扮巡游与互动游戏', '可以穿主题装扮入场', '万圣节会员'),
    ]) {
      final party = old.fixture(
        ref: ref,
        theme: theme,
        description: intro,
        rules: rules,
        state: TogetherJoinState.joined,
        participants: [TogetherParticipant(name: member)],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: KingTheme.dark,
          home: TogetherActivityPage(
            key: ValueKey(ref),
            party: party,
            repository: Feed(),
            onJoin: (_) async {},
            onAdmission: (_) async {},
            onViewed: () {},
            initialReadComplete: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('活动介绍'), findsOneWidget);
      expect(find.text(intro), findsNWidgets(2));
      expect(find.text('参加须知'), findsOneWidget);
      expect(find.text(rules), findsOneWidget);
      expect(find.text('星期五 10月2日'), findsNWidgets(2));
      expect(find.text('已报名'), findsOneWidget);
      expect(find.bySemanticsLabel(member), findsOneWidget);
      expect(find.text('配桌规则'), findsNothing);
      expect(find.bySemanticsLabel('邀请新成员'), findsOneWidget);
    }
    final invite = find.bySemanticsLabel('邀请新成员');
    await tester.ensureVisible(invite);
    await tester.tap(invite);
    await tester.pumpAndSettle();
    for (final label in ['Kingclub好友', '微信好友', '朋友圈', '复制链接', '意见反馈', '更多']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets(
    'shared card crops the top of the activity cover and keeps two single-line fields',
    (tester) async {
      const cover = 'assets/legacy/home/legacy_poster_handsome.webp';
      final party = old.fixture(
        theme: '99元周五卡颜派对',
        storeName: 'KINGCLUB 湖南工大店',
        posterUrl: 'assets/legacy/home/legacy_poster_party.webp',
        posterUrls: [cover],
      );
      expect(party.weeklyFriday, isFalse);
      final invite = TogetherActivityInvite.fromParty(party);
      expect(invite.artwork, party.detailPosters.first);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 168,
                child: TogetherActivityInviteCard(invitation: invite),
              ),
            ),
          ),
        ),
      );
      final time = tester.widget<Text>(find.text('10月2日 21:00–次日02:00'));
      final address = tester.widget<Text>(find.text('KINGCLUB湖南工大店'));
      expect(time.maxLines, 1);
      expect(address.maxLines, 1);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              widget.alignment == Alignment.topCenter &&
              (widget.image as AssetImage).assetName == cover,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'activity reservations and consumption use member bookings only',
    (tester) async {
      final repository = BookingFeed();
      Future<void> mountRecords(bool consumption) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MemberActivityRecords(
                key: ValueKey(consumption),
                consumptionOnly: consumption,
                repository: repository,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mountRecords(false);
      expect(find.text('Paid event'), findsOneWidget);
      expect(find.text('Free event'), findsOneWidget);
      expect(find.text('Unpaid event'), findsNothing);
      await tester.tap(find.text('Paid event'));
      await tester.pumpAndSettle();
      final poster = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName ==
                'assets/legacy/home/legacy_poster_party.webp',
      );
      expect(tester.getSize(poster), const Size.square(76));
      final cover = tester.widget<Image>(poster);
      expect(cover.fit, BoxFit.cover);
      expect(cover.alignment, Alignment.topCenter);
      expect(find.text('paid-booking'), findsOneWidget);
      Navigator.of(tester.element(find.text('paid-booking'))).pop();
      await tester.pumpAndSettle();

      await mountRecords(true);
      expect(find.text('Paid event'), findsOneWidget);
      expect(find.text('Refunded event'), findsOneWidget);
      expect(find.text('Free event'), findsNothing);
      expect(find.text('Unpaid event'), findsOneWidget);
      expect(repository.views, List.filled(2, TogetherFeedView.purchases));
    },
  );

  testWidgets(
    'expired unpaid records close while outstanding payments remain queryable',
    (tester) async {
      final repo = Feed();
      for (final status in ['pending', 'paying']) {
        repo.sessions['future'] = old.fixture(
          theme: '历史活动',
          state: TogetherJoinState.closed,
          bookingStatus: status,
          bookingRef: 'expired-order',
          bookingPayableMinor: 9900,
        );
        await tester.pumpWidget(
          MaterialApp(
            home: TogetherMemberActivityPage(
              key: ValueKey(status),
              view: TogetherFeedView.purchases,
              repository: repo,
              onAdmission: (_) async {},
              onJoin: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('历史活动'));
        await tester.pumpAndSettle();
        expect(find.text('继续付款'), findsNothing);
        expect(find.text('待付款'), findsNothing);
        expect(
          find.text(status == 'pending' ? '已截止 · 未完成报名' : '核对付款'),
          findsOneWidget,
        );
      }
    },
  );

  testWidgets('purchase and history display the actual member receipt', (
    tester,
  ) async {
    final repo = Feed();
    for (final (method, status, refund, compensation) in [
      ('store_balance', null, null, null),
      ('wechat', 'review', null, null),
      ('wechat', 'refunded', 8400, null),
      ('platform_cash', 'refunded', 8400, 8900),
      ('free', 'refunded', 0, 0),
    ]) {
      final refunded = status == 'refunded';
      final free = method == 'free';
      final removed = compensation != null;
      repo.sessions['future'] = old.fixture(
        theme: '活动回执',
        state: status == null
            ? TogetherJoinState.joined
            : TogetherJoinState.cancelled,
        weeklyFriday: !removed,
        activityCancelled: !removed && status != null,
        admissionUsed: status == null,
        bookingStatus: refunded ? 'refunded' : 'paid',
        bookingRef: 'original',
        bookingPayableMinor: free ? 0 : 9900,
        myReceipt: TogetherMemberReceipt(
          method: method,
          paidAt: DateTime(2026, 12, 1, 19),
          paidMinor: free ? 0 : 8400,
          couponName: free ? null : '派对券',
          couponDiscountMinor: free ? 0 : 1000,
          coins: free ? 0 : 50,
          coinDiscountMinor: free ? 0 : 500,
          refundStatus: status,
          refundMinor: refund,
          returnedCoins: refunded && !free ? 50 : null,
          couponRestored: refunded && !free,
          compensationMinor: compensation,
          refundRef: status == null ? null : 'refund',
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: kingSupportedLocales.first,
          supportedLocales: kingSupportedLocales,
          localizationsDelegates: kingLocalizationDelegates,
          home: TogetherMemberActivityPage(
            key: ValueKey((method, status)),
            view: removed
                ? TogetherFeedView.history
                : TogetherFeedView.purchases,
            repository: repo,
            onAdmission: (_) async {},
            onJoin: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('活动回执'));
      await tester.pumpAndSettle();
      expect(find.text('查看入场券'), findsNothing);
      if (free) {
        expect(find.text('已移除'), findsOneWidget);
        expect(find.textContaining('已退款'), findsNothing);
        expect(find.textContaining('原路退回'), findsNothing);
        continue;
      }
      expect(find.text('实付 ¥84.00'), findsOneWidget);
      expect(find.text('派对券 抵扣 ¥10.00'), findsOneWidget);
      expect(find.text('50 金币抵扣 ¥5.00'), findsOneWidget);
      expect(
        find.text('原路退回 ¥84.00'),
        refunded ? findsOneWidget : findsNothing,
      );
      expect(find.text('退回 50 金币'), refunded ? findsOneWidget : findsNothing);
      expect(find.text('另获补偿 ¥89.00'), removed ? findsOneWidget : findsNothing);
      if (status == 'review') {
        expect(find.text('退款待人工核对'), findsOneWidget);
        expect(find.text('退款中'), findsNothing);
        await tester.pumpWidget(
          MaterialApp(
            locale: kingSupportedLocales.first,
            supportedLocales: kingSupportedLocales,
            localizationsDelegates: kingLocalizationDelegates,
            home: Scaffold(
              body: MemberActivityRecords(
                consumptionOnly: true,
                repository: repo,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('活动回执'));
        await tester.pumpAndSettle();
        expect(find.text('退款待人工核对'), findsOneWidget);
        expect(find.text('实付金额'), findsOneWidget);
        expect(find.text('¥84.00'), findsOneWidget);
        expect(find.text('派对券 抵扣 ¥10.00'), findsOneWidget);
        Navigator.of(tester.element(find.text('实付金额'))).pop();
        await tester.pumpAndSettle();
      }
    }
  });

  testWidgets('cancelled one-off event sends paid guests to refund progress', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final party = old.fixture(
      activityCancelled: true,
      weeklyFriday: false,
      state: TogetherJoinState.cancelled,
      bookingStatus: 'paid',
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: kingSupportedLocales.first,
        supportedLocales: kingSupportedLocales,
        localizationsDelegates: kingLocalizationDelegates,
        home: TogetherActivityPage(
          party: party,
          repository: Feed(),
          onJoin: (_) async {},
          onAdmission: (_) async {},
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('退款处理中'), findsOneWidget);
    expect(find.textContaining('购买记录'), findsOneWidget);
    expect(find.bySemanticsLabel('邀请新成员'), findsNothing);
    expect(find.text('查看已有入场券'), findsNothing);
  });

  testWidgets('cancelled Friday bookings reflect the actual refund state', (
    tester,
  ) async {
    final repo = Feed();
    for (final (view, status, used, label) in [
      (TogetherFeedView.history, 'paid', false, '退款中'),
      (TogetherFeedView.purchases, 'refunded', false, '已退款'),
      (TogetherFeedView.purchases, 'pending', false, '已取消'),
      (TogetherFeedView.history, 'paid', true, '已使用'),
      (TogetherFeedView.purchases, 'paid', false, '退款中'),
    ]) {
      repo.sessions['future'] = old.fixture(
        theme: '周五活动',
        weeklyFriday: true,
        activityCancelled: true,
        state: TogetherJoinState.cancelled,
        bookingStatus: status,
        admissionUsed: used,
        bookingRef: 'friday-booking',
        bookingPayableMinor: 9900,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: TogetherMemberActivityPage(
            key: ValueKey((view, status, used)),
            view: view,
            repository: repo,
            onAdmission: (_) async {},
            onJoin: (_) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('周五活动'));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      expect(find.text('查看入场券'), findsNothing);
      expect(find.text('继续付款'), findsNothing);
    }
    await tester.pumpWidget(
      MaterialApp(
        locale: kingSupportedLocales.first,
        supportedLocales: kingSupportedLocales,
        localizationsDelegates: kingLocalizationDelegates,
        home: Scaffold(
          body: MemberActivityRecords(consumptionOnly: true, repository: repo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('退款'));
    await tester.pumpAndSettle();
    expect(find.text('退款中'), findsOneWidget);
    await tester.tap(find.text('周五活动'));
    await tester.pumpAndSettle();
    expect(find.text('退款中'), findsOneWidget);
    expect(find.text('查看入场券'), findsNothing);
    expect(find.text('查看活动'), findsNothing);
  });

  testWidgets('Friday review keeps its layout and changes the weekly roster', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    FlutterSecureStorage.setMockInitialValues({
      'kingclub.auth.session':
          '{"account":{"userAccount":"friday-review-test"}}',
    });
    addTearDown(() => FlutterSecureStorage.setMockInitialValues({}));
    final party = old.fixture(theme: '99元周五卡颜派对', weeklyFriday: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: TogetherActivityPage(
          party: party,
          repository: Feed(),
          onJoin: (_) async {},
          onAdmission: (_) async {},
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('活动介绍'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(party.description).last).dy,
      greaterThan(tester.getTopLeft(find.text('活动介绍')).dy),
    );
    expect(find.text('参加须知'), findsOneWidget);
    expect(find.text(party.rules), findsOneWidget);
    expect(find.text('配桌规则'), findsOneWidget);
    expect(find.text('活动流程演示'), findsNothing);
    expect(find.text('已报名'), findsOneWidget);
    expect(find.text('我的卡座'), findsNothing);
    final card = find.byKey(const ValueKey('together-review-carousel'));
    final firstRoster = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '阿辰',
    );
    final secondRoster = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '远山',
    );
    final myAvatar = find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.label == '我的报名头像',
    );
    expect(find.text('星期五 12月4日'), findsOneWidget);
    expect(myAvatar, findsOneWidget);
    expect(firstRoster, findsOneWidget);
    expect(secondRoster, findsNothing);
    await tester.drag(card, const Offset(-220, 0));
    await tester.pumpAndSettle();
    expect(find.text('星期五 12月11日'), findsOneWidget);
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('38 人已报名'), findsOneWidget);
    expect(find.text('报名'), findsOneWidget);
    expect(myAvatar, findsNothing);
    expect(firstRoster, findsNothing);
    expect(secondRoster, findsOneWidget);
    await tester.tap(find.text('报名'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认'));
    await tester.pumpAndSettle();
    expect(find.text('已报名'), findsOneWidget);
    expect(find.text('39 人已报名'), findsOneWidget);
    expect(myAvatar, findsOneWidget);
    expect(secondRoster, findsOneWidget);
    expect(find.text('我的卡座'), findsNothing);
    await tester.drag(card, const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(find.text('星期五 12月4日'), findsOneWidget);
    expect(find.text('38 人已报名'), findsOneWidget);
    expect(firstRoster, findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('review-orders'),
        theme: KingTheme.dark,
        locale: kingSupportedLocales.first,
        supportedLocales: kingSupportedLocales,
        localizationsDelegates: kingLocalizationDelegates,
        home: MemberOrdersPage(reviewOnly: true, onBack: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('我的订单'), findsOneWidget);
    final nextOrder = find.text('星期五 12月11日 · 已报名 · 审核样例');
    expect(nextOrder, findsOneWidget);
    await tester.tap(nextOrder);
    await tester.pumpAndSettle();
    expect(find.text('活动订单'), findsOneWidget);
    expect(nextOrder, findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  }, skip: !const bool.fromEnvironment('KINGCLUB_AA_INVITATION_REVIEW'));

  testWidgets('AA review keeps the roster and invitation on the activity', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: TogetherInvitationReview(title: '99元周五卡颜派对'),
          ),
        ),
      ),
    );
    expect(find.text('活动流程演示'), findsNothing);
    expect(find.text('我的卡座'), findsNothing);
    await tester.tap(find.text('更多成员（7）'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('一一'), findsOneWidget);
    expect(find.text('一一'), findsNothing);
    await tester.tap(find.bySemanticsLabel('邀请新成员'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('小夏'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('发送邀请 · 预览'));
    await tester.pumpAndSettle();
    expect(find.text('打开小程序'), findsOneWidget);
    expect(find.text('打开 App'), findsOneWidget);
    await tester.tap(find.text('打开 App'));
    await tester.pumpAndSettle();
    expect(find.text('活动报名'), findsOneWidget);
    expect(find.text('入场二维码 · 审核样例'), findsNothing);
    semantics.dispose();
  });

  testWidgets('Friday preview reveals the table at Thursday noon in Beijing', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final semantics = tester.ensureSemantics();
    final release = fridayInvitationReviewRelease(1);
    expect(release, DateTime.utc(2026, 12, 10, 4));
    var now = release.subtract(const Duration(seconds: 2));
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: FridayInvitationReviewOrderPage(week: 1, clock: () => now),
      ),
    );
    expect(find.text('我的卡座'), findsNothing);
    expect(find.text('入场二维码 · 审核样例'), findsNothing);
    now = release;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('我的卡座'), findsOneWidget);
    expect(find.bySemanticsLabel('第一排男生'), findsOneWidget);
    expect(find.bySemanticsLabel('第二排女生'), findsOneWidget);
    expect(find.text('入场二维码 · 审核样例'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('compact card expands to editorial detail and returns', (
    tester,
  ) async {
    await mount(
      tester,
      Feed()
        ..compact = true
        ..cardPublisher = 'store',
    );
    expect(
      find.byKey(const ValueKey('together-compact-future')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('together-card-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byKey(const ValueKey('together-artwork-region-future')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byType(TogetherStoreLogo),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('together-compact-future')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });
  testWidgets('Friday reservation replaces the matching placeholder in place', (
    tester,
  ) async {
    Future<void> show(List<TogetherParticipant> members, {bool quota = true}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: FridayRoster(
                party: old.fixture(
                  participants: members,
                  seatGenders: quota
                      ? [
                          ...List.filled(5, TogetherGender.male),
                          ...List.filled(5, TogetherGender.female),
                        ]
                      : const [],
                ),
              ),
            ),
          ),
        );
    await show([], quota: false);
    expect(find.bySemanticsLabel('空位'), findsNWidgets(10));
    await show([]);
    final women = find.bySemanticsLabel('女生空位');
    expect(women, findsNWidgets(5));
    final slot = tester.getCenter(women.first);
    await show([
      const TogetherParticipant(
        name: '小雨',
        gender: TogetherGender.female,
        seatIndex: 5,
      ),
    ]);
    expect(women, findsNWidgets(4));
    expect(find.bySemanticsLabel('男生空位'), findsNWidgets(5));
    expect(tester.getCenter(find.bySemanticsLabel('小雨')), slot);
    await tester.tapAt(slot);
    await tester.pumpAndSettle();
    expect(find.text('成员资料'), findsOneWidget);
  });

  testWidgets(
    'Friday schedule opens the original invitation sheet from the footer',
    (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      final party = old.fixture(theme: fridayInvitationReviewTitle).scheduleAt((
        ref: 'friday-invite',
        startsAt: DateTime(2099, 12, 18, 20),
      ));
      await tester.pumpWidget(
        MaterialApp(
          theme: KingTheme.dark,
          locale: kingSupportedLocales.first,
          supportedLocales: kingSupportedLocales,
          localizationsDelegates: kingLocalizationDelegates,
          home: TogetherActivityPage(
            party: party,
            repository: Feed(),
            onJoin: (_) async {},
            onAdmission: (_) async {},
            onViewed: () {},
            initialReadComplete: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('分享'));
      await tester.pumpAndSettle();
      for (final label in [
        '分享至',
        '分享不占座，好友需自行报名。',
        'Kingclub好友',
        '微信好友',
        '朋友圈',
        '复制链接',
        '意见反馈',
        '更多',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      await tester.tap(find.text('复制链接'));
      await tester.pumpAndSettle();
      expect(copied, TogetherActivityInvite.fromParty(party).publicLink);
      expect(TogetherActivityInvite.fromMessage(copied!)?.ref, party.ref);
    },
  );

  testWidgets('Friday poster swipes stay separate from switching weeks', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final feed = Feed();
    feed.sessions['future'] = old.fixture(
      ref: 'future',
      year: 2099,
      weeklyFriday: true,
      sessions: [(ref: 'next', startsAt: DateTime(2099, 10, 9, 21))],
      posterUrls: const [
        'assets/legacy/home/legacy_poster_party.webp',
        'assets/legacy/home/legacy_poster_music.webp',
        'assets/legacy/home/legacy_poster_handsome.webp',
      ],
    );
    await mount(tester, feed);
    await tester.tap(find.byKey(const ValueKey('together-card-future')));
    await tester.pumpAndSettle();
    final posters = find.byType(TogetherPosters);
    await tester.ensureVisible(posters);
    await tester.pumpAndSettle();
    expect(find.text('1/3'), findsOneWidget);
    for (final page in [2, 3]) {
      await tester.drag(posters, const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('$page/3'), findsOneWidget);
    }
    expect(feed.detailCalls, 1);
  });

  testWidgets('single poster and public table respect the activity type', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const cover = 'assets/legacy/home/legacy_poster_party.webp';
    const different = 'assets/legacy/home/legacy_poster_handsome.webp';
    for (final signed in [false, true]) {
      final party = TogetherParty(
        ref: 'activity',
        theme: '周末活动',
        cityCode: '430200',
        cityName: '株洲',
        storeRef: 'store',
        storeName: '门店',
        startsAt: DateTime(2099, 10, 2, 20),
        endsAt: DateTime(2099, 10, 3, 2),
        hostName: '发起人',
        merchantHost: !signed,
        collaboratorHost: signed,
        place: '店内',
        capacity: 10,
        participants: const [],
        feeMode: TogetherFeeMode.aa,
        priceMinor: 9900,
        state: TogetherJoinState.available,
        description: '活动说明',
        rules: '',
        assignedTable: 'V8',
        backgroundUrl: cover,
        posterUrl: signed ? different : cover,
      );
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(signed),
          theme: KingTheme.dark,
          home: TogetherActivityPage(
            party: party,
            repository: Feed(),
            onJoin: (_) async {},
            onAdmission: (_) async {},
            onViewed: () {},
            initialReadComplete: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('位置 V8 · 已加入 0/10 人'),
        signed ? findsOneWidget : findsNothing,
      );
      expect(
        find.byType(TogetherPosters),
        signed ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('周五及普通自动配桌活动在配桌后可以申请调座，核销后关闭入口', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final mode in ['waiting', 'assigned', 'friday', 'used']) {
      final used = mode == 'used';
      final waiting = mode == 'waiting';
      final party = old.fixture(
        year: 2099,
        weeklyFriday: mode == 'friday' || used,
        autoSeatHours: 24,
        state: TogetherJoinState.joined,
        assignedTable: waiting ? null : 'A1',
        admissionUsed: used,
        bookingStatus: 'paid',
        tables: waiting
            ? const []
            : const [
                TogetherActivityTable(
                  ref: 'a1',
                  name: 'A1',
                  capacity: 4,
                  maleSeats: 2,
                  femaleSeats: 2,
                  participants: [
                    TogetherParticipant(
                      name: '本人',
                      gender: TogetherGender.male,
                      seatIndex: 1,
                      isMe: true,
                    ),
                  ],
                ),
              ],
      );
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(mode),
          theme: KingTheme.dark,
          home: TogetherActivityPage(
            party: party,
            repository: SecureTogetherPlayRepository(
              readSession: () async => null,
              request: (_, _, _) async => fail('浏览调座不能改动原座'),
            ),
            onJoin: (_) async => fail('已付票不能重新下单'),
            onAdmission: (_) async {},
            onViewed: () {},
            initialReadComplete: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.text('申请调整座位');
      if (waiting) {
        expect(find.text('我的卡座 · 待分配'), findsOneWidget);
        expect(
          find.textContaining('2099-10-01 21:00（北京时间）统一分桌'),
          findsOneWidget,
        );
        expect(button, findsNothing);
        continue;
      }
      expect(find.textContaining('预计 2099-10-01'), findsNothing);
      expect(button, used ? findsNothing : findsOneWidget);
      if (!used) {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(find.text('当前座位 · A1 · 2 号'), findsOneWidget);
        expect(find.text('下一步，填写调座原因'), findsOneWidget);
      }
    }
  });

  testWidgets('full roster keeps store entry and names seats for review', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final party = old.fixture(
      year: 2099,
      count: 10,
      tables: const [
        TogetherActivityTable(
          ref: 'booth',
          name: '临窗卡座',
          capacity: 10,
          maleSeats: 5,
          femaleSeats: 5,
        ),
      ],
      seatRequests: [
        for (final choice in [
          const TogetherSeatChoice.selected('booth', 1),
          const TogetherSeatChoice.random(),
        ])
          {'ref': 'move', 'choice': choice.toJson(), 'reason': '与朋友同桌'},
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: TogetherActivityPage(
          party: party,
          repository: SecureTogetherPlayRepository(
            readSession: () async => null,
            request: (_, _, _) async => fail('不应重复请求'),
          ),
          onJoin: (_) async {},
          onAdmission: (_) async {},
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final store = find.widgetWithText(ListTile, party.storeName);
    expect(tester.widget<ListTile>(store).onTap, isNotNull);
    expect(find.text('目标座位 · 临窗卡座 · 2 号'), findsOneWidget);
    expect(find.text('目标座位 · 系统随机分配'), findsOneWidget);
    expect(find.text('批准'), findsNWidgets(2));
  });

  testWidgets('每日系列 31 场跨月选择，资格、桌位、价格和报名都跟随当前场次', (tester) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final feed = Feed();
    final dates = [
      for (var i = 0; i < 31; i++)
        (ref: 'series-$i', startsAt: DateTime(2099, 10, 30 + i, 21)),
    ];
    for (final i in [0, 30]) {
      feed.sessions[dates[i].ref] = old.fixture(
        ref: dates[i].ref,
        year: 2099,
        day: 30 + i,
        sessions: dates.where((date) => date.ref != dates[i].ref).toList(),
        eligible: i == 30,
        eligibilityReasons: i == 0 ? ['本场年龄不符'] : [],
        personalPriceMinor: i == 30 ? 7600 : null,
        tables: [
          TogetherActivityTable(
            ref: 'table-$i',
            name: 'A$i',
            capacity: 10,
            maleSeats: 5,
            femaleSeats: 5,
          ),
        ],
      );
    }
    TogetherParty? joined;
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: TogetherActivityPage(
          party: feed.sessions.values.first,
          repository: feed,
          onJoin: (party) async => joined = party,
          onAdmission: (_) async {},
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('together-session-picker'));
    final action = find.byType(TogetherActivityAction);
    expect(find.text('选择场次 · 共31场'), findsOneWidget);
    expect(find.textContaining('本场年龄不符'), findsOneWidget);
    expect(tester.widget<TogetherActivityAction>(action).onPressed, isNull);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -1600));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('11月29日  21:00').last);
    await tester.pumpAndSettle();
    expect(feed.detailCalls, 1);
    expect(tester.widget<DropdownButton<String>>(picker).value, 'series-30');
    expect(find.textContaining('本场年龄不符'), findsNothing);
    expect(find.text('¥76.00'), findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(joined?.ref, 'series-30');
    expect(joined?.tables.single.name, 'A30');
    expect(joined?.personalPriceMinor, 7600);

    feed.failDetail = true;
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('11月28日  21:00').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('切换失败'), findsOneWidget);
    expect(tester.widget<DropdownButton<String>>(picker).value, 'series-30');
    expect(find.text('¥76.00'), findsOneWidget);
  });
  testWidgets('Friday detail and reservation show the same member quote', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final feed = Feed();
    feed.sessions['future'] = old.fixture(
      ref: 'future',
      year: 2099,
      weeklyFriday: true,
      scheduleOnly: true,
      eligible: true,
      personalBasePriceMinor: 5000,
      ageSurchargeMinor: 2000,
      personalPriceMinor: 7000,
    );
    await mount(tester, feed);
    await tester.tap(find.byKey(const ValueKey('together-card-future')));
    await tester.pumpAndSettle();
    const breakdown = '入场费用 ¥50.00 + 年龄附加费 ¥20.00';
    expect(find.text('¥70.00'), findsOneWidget);
    expect(find.text(breakdown), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '预定'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    for (final line in ['¥70.00', breakdown]) {
      expect(
        find.descendant(of: sheet, matching: find.text(line)),
        findsOneWidget,
      );
    }
  });

  testWidgets('Friday explains why a member cannot reserve', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final feed = Feed();
    feed.sessions['future'] = old.fixture(
      ref: 'future',
      year: 2099,
      weeklyFriday: true,
      eligible: false,
      eligibilityReasons: ['活动年龄上限为29周岁'],
    );
    await mount(tester, feed);
    await tester.tap(find.byKey(const ValueKey('together-card-future')));
    await tester.pumpAndSettle();
    expect(find.textContaining('活动年龄上限为29周岁'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, '暂不可订');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
  });

  testWidgets('paused offer is distinct from an unplanned table', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final feed = Feed();
    feed.sessions['future'] = old.fixture(
      ref: 'future',
      year: 2099,
      weeklyFriday: true,
      scheduleOnly: true,
      bookingUnavailable: true,
      offerUnavailable: true,
    );
    await mount(tester, feed);
    await tester.tap(find.text('查看'));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, '暂停预订');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.text('本场暂时停止预订，请稍后再试'), findsOneWidget);
    expect(find.text('待定桌'), findsNothing);
  });

  testWidgets(
    'unconfirmed Friday stays readable and can switch to a paying order',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final feed = Feed();
      feed.sessions['future'] = old.fixture(
        ref: 'future',
        theme: fridayInvitationReviewTitle,
        weeklyFriday: true,
        year: 2099,
        scheduleOnly: true,
        bookingUnavailable: true,
        sessions: [
          (ref: 'published-next', startsAt: DateTime(2099, 10, 9, 21)),
        ],
      );
      feed.sessions['published-next'] = old.fixture(
        ref: 'published-next',
        theme: fridayInvitationReviewTitle,
        weeklyFriday: true,
        year: 2099,
        day: 9,
        bookingStatus: 'paying',
        bookingPayableMinor: 9900,
        eligible: false,
        eligibilityReasons: ['会员等级未达到本场要求'],
        state: TogetherJoinState.pendingPayment,
        bookingUnavailable: true,
      );
      String? checked;
      await mount(tester, feed, join: (p) async => checked = p.ref);
      await tester.tap(find.text('查看'));
      await tester.pumpAndSettle();
      final waiting = find.widgetWithText(FilledButton, '待定桌');
      expect(tester.widget<FilledButton>(waiting).onPressed, isNull);
      expect(find.text('门店确认桌台后开放预定'), findsOneWidget);
      expect(find.textContaining('之后报名自动补位'), findsOneWidget);
      expect(find.textContaining('未操作则照常开场'), findsOneWidget);
      expect(find.textContaining('退还实付金额和抵扣权益'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('together-kicker-published-next')),
        findsOneWidget,
      );
      await tester.dragFrom(const Offset(340, 180), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text('原单优惠前金额'), findsOneWidget);
      expect(find.text('¥99.00'), findsOneWidget);
      expect(find.textContaining('会员等级未达到本场要求'), findsNothing);
      await tester.tap(find.widgetWithText(FilledButton, '核对付款'));
      expect(checked, 'published-next');
    },
  );
  testWidgets('Friday swipe loads the selected session by ref', (tester) async {
    await tester.binding.setSurfaceSize(const Size(402, 874));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const title = '99元周五卡颜派对';
    final feed = Feed();
    String? admitted;
    for (final day in [2, 9]) {
      feed.sessions['day$day'] = old.fixture(
        ref: 'day$day',
        day: day,
        theme: title,
        weeklyFriday: true,
        cardKicker: '周五',
        description: '场次$day',
        bookingUnavailable: day == 9,
        state: day == 9
            ? TogetherJoinState.joined
            : TogetherJoinState.available,
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        home: TogetherActivityPage(
          party: feed.sessions.values.first,
          feed: feed.sessions.values.toList(),
          repository: feed,
          onJoin: (_) async => fail('不能在停售后新预定'),
          onAdmission: (party) async => admitted = party.ref,
          onViewed: () {},
          initialReadComplete: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('本场时间'), findsNothing);
    final heroDate = find.byKey(const ValueKey('together-kicker-day2'));
    final origin = tester.getTopLeft(heroDate);
    final finger = await tester.startGesture(const Offset(300, 180));
    await finger.moveBy(const Offset(-72, 0));
    await tester.pump();
    await finger.moveBy(const Offset(-48, 0));
    await tester.pump();
    expect(tester.getTopLeft(heroDate).dx, lessThan(origin.dx));
    await finger.cancel();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(heroDate), origin);
    final second = feed.sessions.remove('day9')!;
    feed.failDetail = true;
    await tester.dragFrom(const Offset(340, 180), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(feed.detailCalls, 1);
    expect(tester.getTopLeft(heroDate), origin);
    final closed = find.widgetWithText(FilledButton, '已截止');
    expect(tester.widget<FilledButton>(closed).onPressed, isNull);
    expect(
      tester
          .widget<OutlinedButton>(find.widgetWithText(OutlinedButton, '分享'))
          .onPressed,
      isNull,
    );
    feed.failDetail = false;
    feed.sessions['day9'] = second;
    for (final dx in [-300.0, 300.0]) {
      await tester.dragFrom(Offset(dx < 0 ? 340 : 60, 180), Offset(dx, 0));
      await tester.pumpAndSettle();
      expect(find.text(dx < 0 ? '场次9' : '场次2'), findsWidgets);
      if (dx < 0) {
        await tester.tap(find.widgetWithText(FilledButton, '已预定'));
        expect(admitted, 'day9');
      }
    }
  });

  test('Friday calendar rolls at closing time in Beijing', () {
    final oldParty = old.fixture(day: 2, state: TogetherJoinState.closed);
    final start = oldParty.nextFridayStart(DateTime.utc(2026, 12, 14));
    expect(start, DateTime(2026, 12, 18, 21));
    expect(oldParty.nextFridayStart(DateTime.utc(2026, 12, 18, 17, 59)), start);
    expect(
      oldParty.nextFridayStart(DateTime.utc(2026, 12, 18, 18)),
      DateTime(2026, 12, 25, 21),
    );
    final schedule = oldParty.scheduleAt((ref: 'friday-slot', startsAt: start));
    expect(schedule.ref, 'friday-slot');
    expect(schedule.canAct, isFalse);
    expect(schedule.participants, isEmpty);
  });

  testWidgets('ended recommendation is hidden', (tester) async {
    await mount(tester, Feed()..ended = true, join: (_) async {});
    expect(find.text('已结束'), findsNothing);
    expect(find.byKey(const ValueKey('together-compact-future')), findsNothing);
  });
  testWidgets('unselected cards stay hidden through both opaque transitions', (
    tester,
  ) async {
    final repo = Feed()..includeOther = true;
    await mount(tester, repo);
    final other = find.byKey(
      const ValueKey('today-card-visibility-other'),
      skipOffstage: false,
    );
    expect(tester.widget<Opacity>(other).opacity, 1);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump();
    expect(tester.widget<Opacity>(other).opacity, 0);
    expect(
      tester
          .widget<Opacity>(
            find.byKey(
              const ValueKey('today-header-visibility'),
              skipOffstage: false,
            ),
          )
          .opacity,
      0,
    );
    final scaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byType(Scaffold),
      ),
    );
    expect(scaffold.backgroundColor?.a, 1);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<Opacity>(other).opacity, 0);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(other).opacity, 1);
    expect(repo.calls, [TogetherFeedView.recommendations]);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'both card trees survive Hero handoff without remounting images',
    (tester) async {
      final repo = Feed();
      await mount(tester, repo);
      final cards = find.byType(TogetherArtworkContrast, skipOffstage: false);
      final source = tester.state(cards);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      await tester.pump();
      final states = tester.stateList(cards).toList();
      expect(states, hasLength(3));
      expect(states, contains(same(source)));
      final target = states[1];
      await tester.pumpAndSettle();
      expect(tester.stateList(cards), contains(same(target)));
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pumpAndSettle();
      expect(tester.state(cards), same(source));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'flight grows only artwork while footer controls keep their size',
    (tester) async {
      await mount(tester, Feed());
      final source = find.byKey(const ValueKey('together-join-future'));
      final before = tester.getRect(
        find.descendant(
          of: source,
          matching: find.byKey(const ValueKey('together-action-pill')),
        ),
      );
      await tester.tap(source);
      await tester.pump();
      Future<void> checkFlight() async {
        final flight = find.byKey(
          const ValueKey('together-card-flight-content'),
        );
        expect(flight, findsOneWidget);
        final button = find.descendant(
          of: flight,
          matching: find.byKey(const ValueKey('together-action-pill')),
        );
        expect(tester.getRect(button).size, before.size);
        final seats = tester.widget<TogetherMemberAvatar>(
          find.descendant(
            of: flight,
            matching: find.byType(TogetherMemberAvatar),
          ),
        );
        expect(seats.size, 48);
        final title = tester.widget<Text>(
          find.descendant(
            of: flight,
            matching: find.byKey(
              const ValueKey('together-editorial-title-future'),
            ),
          ),
        );
        expect(title.style!.fontSize, 24);
        expect(
          find.descendant(
            of: flight,
            matching: find.byType(TogetherActivityAction),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: flight, matching: find.byType(FittedBox)),
          findsNothing,
        );
        expect(
          tester
              .getRect(
                find.descendant(
                  of: flight,
                  matching: find.byType(TogetherMemberAvatar),
                ),
              )
              .size,
          const Size(48, 48),
        );
      }

      await tester.pump(const Duration(milliseconds: 90));
      await checkFlight();
      await tester.pump(const Duration(milliseconds: 90));
      await checkFlight();
      await tester.pumpAndSettle();
      final detail = find.byType(TogetherActivityPage);
      final detailPill = find.descendant(
        of: detail,
        matching: find.byKey(const ValueKey('together-action-pill')),
      );
      expect(tester.getRect(detailPill).size, before.size);
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await checkFlight();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('expansion keeps content without blur or loading indicators', (
    tester,
  ) async {
    final repo = Feed();
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    await tester.pump();
    expect(repo.detailCalls, 0);
    expect(find.text('参加须知'), findsNothing);
    expect(
      find.byKey(const ValueKey('together-card-flight-content')),
      findsOneWidget,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is BackdropFilter && widget.enabled,
      ),
      findsNothing,
    );
    await tester.pumpAndSettle();
    expect(repo.detailCalls, 1);
    expect(find.text('参加须知'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(repo.calls, [TogetherFeedView.recommendations]);
    expect(find.text('加入'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('together-card-flight-content')),
      findsNothing,
    );
  });
  testWidgets(
    'Today uses cross-date feed and menu preserves exact classification',
    (tester) async {
      final repo = Feed();
      await mount(tester, repo);
      expect(find.text('推荐'), findsOneWidget);
      expect(repo.calls, [TogetherFeedView.recommendations]);
      expect(find.byType(TogetherAvailableRow), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('today-menu')));
      await tester.pumpAndSettle();
      for (final label in ['返回首页', '切换城市', '切换商店', '选择时间', '今日推荐']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'first View opens detail, marks only successful read, Join buys directly',
    (tester) async {
      var buys = 0;
      final repo = Feed();
      await mount(
        tester,
        repo,
        join: (_) async {
          buys++;
        },
      );
      expect(find.text('查看'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pumpAndSettle();
      expect(find.byType(TogetherActivityPage), findsOneWidget);
      final detail = find.descendant(
        of: find.byType(TogetherActivityPage),
        matching: find.byKey(const ValueKey('together-join-future')),
      );
      expect(
        find.descendant(of: detail, matching: find.text('加入')),
        findsOneWidget,
      );
      await tester.tap(detail);
      await tester.pumpAndSettle();
      expect(buys, 1);
      await tester.tap(find.byKey(const ValueKey('together-close-detail')));
      await tester.pumpAndSettle();
      expect(find.text('加入'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('together-join-future')));
      await tester.pumpAndSettle();
      expect(buys, 2);
      expect(find.byType(TogetherActivityPage), findsNothing);
      // Card body continues to show detail even after View has unlocked Join.
      await tester.tap(find.byKey(const ValueKey('together-card-future')));
      await tester.pumpAndSettle();
      expect(find.byType(TogetherActivityPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('已读普通卡从推荐直接加入时读取最新选座信息，已付后可直接开票', (tester) async {
    await TogetherReadHistory('member-test').mark('future');
    final repo = Feed();
    TogetherParty? joined, admitted;
    await mount(
      tester,
      repo,
      join: (party) async {
        joined = party;
        repo.sessions['future'] = old.fixture(
          ref: 'future',
          state: TogetherJoinState.joined,
          bookingStatus: 'paid',
          bookingRef: 'paid-order',
        );
      },
      admission: (party) async => admitted = party,
    );
    repo.sessions['future'] = old.fixture(
      ref: 'future',
      eligible: true,
      tables: const [
        TogetherActivityTable(
          ref: 'table',
          name: 'A6',
          capacity: 10,
          maleSeats: 5,
          femaleSeats: 5,
        ),
      ],
    );
    await tester.tap(find.text('加入'));
    await tester.pumpAndSettle();
    expect(joined?.tables.single.name, 'A6');
    expect(find.byType(TogetherActivityPage), findsNothing);
    await tester.tap(find.text('入场券'));
    await tester.pumpAndSettle();
    expect(admitted?.bookingRef, 'paid-order');
    expect(repo.detailCalls, 1);
  });
  testWidgets('推荐加入前资格变化时用同一次详情显示原因，不进入付款', (tester) async {
    await TogetherReadHistory('member-test').mark('future');
    final repo = Feed();
    var joins = 0;
    await mount(tester, repo, join: (_) async => joins++);
    repo.sessions['future'] = old.fixture(
      ref: 'future',
      eligible: false,
      eligibilityReasons: const ['请先完善生日资料'],
    );
    await tester.tap(find.text('加入'));
    await tester.pumpAndSettle();
    expect(joins, 0);
    expect(repo.detailCalls, 1);
    expect(find.textContaining('请先完善生日资料'), findsOneWidget);
  });
  testWidgets('failed detail never unlocks direct purchase', (tester) async {
    final repo = Feed()..failDetail = true;
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('together-join-future')));
    await tester.pumpAndSettle();
    expect(find.textContaining('暂时无法加载活动详情'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('together-close-detail')));
    await tester.pumpAndSettle();
    expect(find.text('查看'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unused ticket menu opens original ticket layout', (
    tester,
  ) async {
    final repo = Feed();
    await mount(tester, repo);
    await tester.tap(find.byKey(const ValueKey('today-avatar-menu')));
    await tester.pumpAndSettle();
    expect(find.text('我发起的活动'), findsNothing);
    await tester.tap(find.text('可用活动券'));
    await tester.pumpAndSettle();
    expect(repo.calls.last, TogetherFeedView.tickets);
    expect(find.byType(TogetherPartyCard), findsOneWidget);
    expect(find.text('返回今日'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('签约场次在同一次本人活动读取中展示服务端收益，按需显示冲正和下笔生效时间', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <String>[];
    final repo = SecureTogetherPlayRepository(
      readSession: () async => {
        'account': {'userAccount': 'member'},
        'sessionId': 'session',
        'apiKeyId': 'key',
        'apiKey': 'secret',
      },
      request: (id, params, _) async {
        calls.add(id);
        expect(params, {'view': 'hosted', 'limit': 20});
        return {
          'result': {
            'view': 'hosted',
            'items': [
              {
                'ref': 'contract-event',
                'theme': '音乐派对',
                'storeName': '门店',
                'publisherType': 'collaborator',
                'status': 'ended',
                'startsAt': '2030-01-01T12:00:00.000Z',
                'endsAt': '2030-01-01T18:00:00.000Z',
                'capacity': 8,
                'paidCount': 6,
                'admittedCount': 4,
                'organizerEarnings': {
                  'rateBps': 1225,
                  'eligibleCents': '590305',
                  'pendingCents': '8020',
                  'maturedCents': '60450',
                  'reversedCents': '915',
                  'nextAvailableAt': '2030-01-08T16:12:00.000Z',
                },
              },
            ],
          },
        };
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: KingTheme.dark,
        locale: kingSupportedLocales.first,
        supportedLocales: kingSupportedLocales,
        localizationsDelegates: kingLocalizationDelegates,
        home: TogetherHostedPage(repository: repo),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, ['K261004001985']);
    for (final label in [
      '合同带局费率',
      '12.25%',
      '¥5,903.05',
      '¥80.20',
      '¥604.50',
      '已冲正',
      '¥9.15',
      '2030-01-09 00:12 北京时间',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.textContaining('已生效金额不等于可提现余额'), findsOneWidget);
    expect(find.text('押金明细'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'hosted events page keeps host deposits separate from guest payments',
    (tester) async {
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = HostedFeed();
      await mount(tester, repo);
      await tester.tap(find.byKey(const ValueKey('today-avatar-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('我发起的活动'));
      await tester.pumpAndSettle();
      expect(repo.hostedCalls, [null]);
      expect(repo.depositCalls, isEmpty);
      expect(find.text('个人发起'), findsOneWidget);
      expect(find.textContaining('请联系门店工作人员处理'), findsOneWidget);
      expect(find.text('门店官方'), findsOneWidget);
      expect(find.text('已排期'), findsOneWidget);
      expect(find.text('签约合作者'), findsOneWidget);
      expect(find.text('合同带局费率'), findsNothing);
      expect(
        find.text('2027-01-01 20:00 – 2027-01-02 02:00'),
        findsNWidgets(3),
      );
      expect(find.text('报名 6'), findsNWidgets(3));
      expect(find.text('核销 4'), findsNWidgets(3));
      expect(find.text('容量 10'), findsNWidgets(3));
      expect(find.text('押金明细'), findsOneWidget);
      expect(find.textContaining('待确认结算'), findsNothing);
      await tester.tap(find.text('押金明细'));
      await tester.pumpAndSettle();
      expect(find.text('商家实收'), findsOneWidget);
      expect(find.text('¥50.00'), findsOneWidget);
      expect(find.text('本次核销解冻'), findsOneWidget);
      expect(find.text('¥0.00'), findsNWidgets(2));
      await tester.ensureVisible(find.text('加载更多'));
      await tester.tap(find.text('加载更多'));
      await tester.pumpAndSettle();
      expect(repo.depositCalls, [('个人场', null), ('个人场', 'entry')]);
      expect(find.text('发布冻结'), findsOneWidget);
      expect(find.text('本次核销解冻'), findsOneWidget);
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('加载更多'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('加载更多'));
      await tester.pumpAndSettle();
      expect(repo.hostedCalls, [null, 'cursor']);
      expect(find.text('无押金冻结记录'), findsOneWidget);
      expect(find.text('已取消'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('待确认结算'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('¥75.00'), findsOneWidget);
      expect(find.text('剩余押金继续冻结，待确认结算。'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  test(
    'viewed activity preference is bounded and isolated by member',
    () async {
      final a = TogetherReadHistory('a');
      await a.mark('event-one');
      expect(await TogetherReadHistory('a').load(), contains('event-one'));
      expect(await TogetherReadHistory('b').load(), isEmpty);
    },
  );
}
