import '../../club/data/storage_attention.dart';
import '../../home/data/home_content_repository.dart';
import '../../contacts/presentation/public_member_page.dart';

import 'package:kingclub/src/core/design_system/king_notice.dart';

import 'dart:ui';
import 'dart:async';

import '../../messaging/data/desktop_badge.dart';

import 'package:flutter/material.dart';

import '../../content/presentation/content_feed_page.dart';
import '../../contacts/presentation/contacts_page.dart';
import '../../contacts/presentation/blacklist_page.dart';
import '../../contacts/presentation/friendship_pages.dart';
import '../../contacts/presentation/user_profile_page.dart';
import '../../club/presentation/private_storage_page.dart';
import '../../club/data/storage_repository.dart';
import '../../home/presentation/home_page.dart';
import '../../messaging/presentation/conversations_page.dart';
import '../../messaging/presentation/direct_chat_page.dart';
import '../../messaging/presentation/system_notifications_page.dart';
import '../../messaging/presentation/system_notice_copy.dart';
import '../../messaging/data/system_notices_controller.dart';
import '../../messaging/data/system_notices_repository.dart';
import '../../auth/data/auth_repository_provider.dart';
import '../../../core/networking/kingclub_realtime.dart';
import '../../../core/session/secure_session_store.dart';
import '../../commerce/presentation/member_orders_page.dart';
import '../../membership_wallet/presentation/asset_ledger_page.dart';
import '../../profile_settings/presentation/edit_profile_page.dart';
import '../../profile_settings/data/profile_cover_store.dart';
import '../../profile_settings/presentation/my_profile_page.dart';
import '../../scanner/presentation/safe_scanner_page.dart';

enum AppShellDemoState {
  ready,
  offline,
  sessionTransition,
  membershipTransition,
}

class AppShellPage extends StatefulWidget {
  const AppShellPage({
    super.key,
    required this.onOpenScanner,
    required this.onOpenTogether,
    required this.onOpenParty,
    this.onOpenOrdering,
    this.onOpenAssets,
    this.onOpenEditProfile,
    this.onOpenPersonalQr,
    this.onOpenSettings,
    this.onOpenOrders,
    this.onOpenReservations,
    this.onSessionResetRequested,
    this.profileCoverStore,
    this.storageRepository,
    this.onOpenFriendRequests,
    this.onOpenAddFriend,
    this.onOpenBlacklist,
    this.onOpenUserProfile,
    this.onOpenContentAuthor,
    this.onMembershipReviewRequested,
    this.onDestinationReselected,
    this.initialDemoState = AppShellDemoState.ready,
    this.initialIndex = 0,
    this.realChat = false,
    this.initialSystemUnreadCount = 3,
    this.initialFriendUnreadCount = 2,
    this.systemNotices,
  });

  final Future<SafeScanDestination?> Function(
    BuildContext context,
    int originIndex,
  )
  onOpenScanner;
  final VoidCallback onOpenTogether;
  final VoidCallback onOpenParty;
  final VoidCallback? onOpenOrdering;
  final ValueChanged<AssetLedgerType>? onOpenAssets;
  final Future<EditableProfileResult?> Function(
    String nickname,
    String signature,
    String coverAsset,
  )?
  onOpenEditProfile;
  final VoidCallback? onOpenPersonalQr;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenOrders;
  final VoidCallback? onOpenReservations;
  final VoidCallback? onSessionResetRequested;
  final bool realChat;
  final ProfileCoverStore? profileCoverStore;
  final StorageRepository? storageRepository;
  final VoidCallback? onOpenFriendRequests;
  final VoidCallback? onOpenAddFriend;
  final VoidCallback? onOpenBlacklist;
  final ValueChanged<String>? onOpenUserProfile;
  final ValueChanged<String>? onOpenContentAuthor;
  final VoidCallback? onMembershipReviewRequested;
  final ValueChanged<int>? onDestinationReselected;
  final AppShellDemoState initialDemoState;
  final int initialIndex;
  final int initialSystemUnreadCount;
  final int initialFriendUnreadCount;
  final SystemNoticesController? systemNotices;

  @override
  State<AppShellPage> createState() => _AppShellPageState();
}

class _AppShellPageState extends State<AppShellPage>
    with WidgetsBindingObserver {
  SystemNoticesController? _systemNotices;
  StorageAttention? _storageAttention;
  void _storageChanged() {
    if (mounted) setState(() {});
  }

  StreamSubscription<Map<String, dynamic>>? _businessEvents;
  StreamSubscription<void>? _systemSession;
  Timer? _systemPoll;
  bool _foreground = true;
  bool _ownsSystemNotices = false;
  late int _selectedIndex;
  bool _scannerOpening = false;
  int _messagesPageIndex = 1;
  bool _friendMuted = false;
  late int _systemNotificationsUnread;
  late int _friendConversationUnread;
  int _pendingFriendRequests = 0;
  late AppShellDemoState _shellState;
  int _homeReselectSignal = 0;
  int _profileReselectSignal = 0;

  static const _destinations = [
    _ShellDestination('首页', 'tabBar_home.png', 'tabBar_home_a.png'),
    _ShellDestination('消息', 'tabBar_chat.png', 'tabBar_chat_a.png'),
    _ShellDestination('内容', 'content-heart.png', 'content-heart.png'),
    _ShellDestination('储物袋', 'tabBar_bx.png', 'tabBar_bx_a.png'),
    _ShellDestination('我的', 'tabBar_my.png', 'tabBar_my_a.png'),
  ];

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex.clamp(0, _destinations.length - 1);
    _systemNotificationsUnread = widget.realChat
        ? 0
        : widget.initialSystemUnreadCount.clamp(0, 9999);
    _friendConversationUnread = widget.realChat
        ? 0
        : widget.initialFriendUnreadCount.clamp(0, 9999);
    _shellState = widget.initialDemoState;
    WidgetsBinding.instance.addObserver(this);
    _bindSystemNotices();
  }

  void _bindSystemNotices() {
    if (!widget.realChat) return;
    _storageAttention = StorageAttention(
      widget.storageRepository ?? RealStorageRepository(),
    )..addListener(_storageChanged);
    unawaited(_storageAttention!.refresh());
    _systemNotices =
        widget.systemNotices ??
        SystemNoticesController(
          SystemNoticesRepository.secure(kingclubApiBaseUrl),
        );
    _ownsSystemNotices = widget.systemNotices == null;
    _systemNotices!.addListener(_systemChanged);
    _systemSession = SecureSessionStore.changes.stream.listen((_) {
      _storageAttention?.reset();
      if (_foreground) {
        scheduleMicrotask(_refreshSystem);
        unawaited(_storageAttention?.refresh());
      }
    });
    _businessEvents = KingclubRealtime.shared.events.listen((event) {
      if (_foreground &&
          {
            'connection.ready',
            'storage.changed',
          }.contains(event['eventType'])) {
        unawaited(_storageAttention?.refresh());
      }
      if (_foreground &&
          {
            'connection.ready',
            'commerce.changed',
            'storage.changed',
            'balance.changed',
            'system.changed',
          }.contains(event['eventType'])) {
        _refreshSystem();
      }
    });
    _systemPoll = Timer.periodic(const Duration(seconds: 60), (_) {
      if (_foreground) _refreshSystem();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshSystem();
    });
  }

  void _systemChanged() {
    if (!mounted) return;
    setState(
      () => _systemNotificationsUnread = _systemNotices!.summary.unreadCount,
    );
    unawaited(
      DesktopBadge.update(
        _friendConversationUnread + _systemNotificationsUnread,
      ),
    );
  }

  void _refreshSystem() {
    if (mounted && _foreground && _systemNotices != null) {
      unawaited(_systemNotices!.refresh());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _refreshSystem();
      unawaited(_storageAttention?.refresh());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unbindSystemNotices();
    super.dispose();
  }

  void _unbindSystemNotices() {
    _storageAttention?.dispose();
    _storageAttention = null;
    _systemPoll?.cancel();
    _businessEvents?.cancel();
    _systemSession?.cancel();
    _systemNotices?.removeListener(_systemChanged);
    if (_ownsSystemNotices) _systemNotices?.dispose();
    _systemNotices = null;
    _ownsSystemNotices = false;
  }

  @override
  void didUpdateWidget(covariant AppShellPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.realChat != oldWidget.realChat ||
        widget.systemNotices != oldWidget.systemNotices) {
      _unbindSystemNotices();
      _bindSystemNotices();
    }
    if (widget.realChat && !oldWidget.realChat) {
      _systemNotificationsUnread = 0;
      _friendConversationUnread = 0;
      _pendingFriendRequests = 0;
    }
  }

  Future<void> _openScanner() async {
    if (_scannerOpening || _navigationLocked) return;
    _scannerOpening = true;
    final destination = await widget.onOpenScanner(context, _selectedIndex);
    if (!mounted) return;
    if (destination != null) {
      _openScannedDestination(context, destination);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    _scannerOpening = false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _selectedIndex == 0 || _navigationLocked,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || _selectedIndex == 0 || _navigationLocked) return;
        setState(() => _selectedIndex = 0);
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        extendBody: true,
        body: Stack(
          children: [
            IndexedStack(
              index: _selectedIndex,
              children: [
                HomePage(
                  repository: HomeContentRepository.secure(kingclubApiBaseUrl),
                  reselectSignal: _homeReselectSignal,
                  onOpenTogether: widget.onOpenTogether,
                  onOpenParty: widget.onOpenParty,
                  onOpenScanner: _openScanner,
                  onSessionResetRequested: widget.onSessionResetRequested,
                ),
                IndexedStack(
                  index: _messagesPageIndex,
                  children: [
                    ContactsPage(
                      chatUnreadCount:
                          _friendConversationUnread +
                          _systemNotificationsUnread,
                      realData: widget.realChat,
                      onPendingRequestsChanged: (count) {
                        if (!mounted || count == _pendingFriendRequests) return;
                        setState(() => _pendingFriendRequests = count);
                      },
                      active: _selectedIndex == 1 && _messagesPageIndex == 0,
                      onOpenChat: () => setState(() => _messagesPageIndex = 1),
                      onScan: _openScanner,
                      onPersonalQr: widget.onOpenPersonalQr,
                      onIntent: _handleContactIntent,
                      onSessionResetRequested: widget.onSessionResetRequested,
                    ),
                    ConversationsPage(
                      realData: widget.realChat,
                      pendingRequests: _pendingFriendRequests,
                      friendMuted: _friendMuted,
                      active: _selectedIndex == 1 && _messagesPageIndex == 1,
                      systemUnreadCount: _systemNotificationsUnread,
                      systemMessageDate:
                          _systemNotices?.summary.latest?.occurredAt,
                      systemMessagePreview:
                          _systemNotices?.summary.latest == null
                          ? null
                          : systemNoticeText(
                              context,
                              _systemNotices!.summary.latest!.kind,
                            ),
                      initialFriendUnreadCount: _friendConversationUnread,
                      onFriendUnreadChanged: (count) {
                        if (!mounted || count == _friendConversationUnread) {
                          return;
                        }
                        setState(() => _friendConversationUnread = count);
                        if (widget.realChat) {
                          unawaited(
                            DesktopBadge.update(
                              count + _systemNotificationsUnread,
                            ),
                          );
                        }
                      },
                      onOpenContacts: () =>
                          setState(() => _messagesPageIndex = 0),
                      onAddFriend: _openAddFriend,
                      onScan: _openScanner,
                      onPersonalQr: widget.onOpenPersonalQr,
                      onOpenSystemNotifications: _openSystemNotifications,
                      onOpenDirectChat: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          allowSnapshotting: false,
                          builder: (_) => DirectChatPage(
                            initialMuted: _friendMuted,
                            onMutedChanged: (value) {
                              if (mounted) setState(() => _friendMuted = value);
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                ContentFeedPage(
                  active: _selectedIndex == 2,
                  onOpenAuthor: (targetRef) {
                    if (widget.onOpenContentAuthor != null) {
                      widget.onOpenContentAuthor!(targetRef);
                    } else {
                      _showIntent('作者主页安全意图');
                    }
                  },
                  onReturnHome: () => setState(() => _selectedIndex = 0),
                  onSessionResetRequested: widget.onSessionResetRequested,
                ),
                PrivateStoragePage(
                  active: _selectedIndex == 3,
                  repository: widget.storageRepository,
                  onViewed: (items) =>
                      unawaited(_storageAttention?.viewed(items)),
                ),
                MyProfilePage(
                  active: _selectedIndex == 4,
                  reselectSignal: _profileReselectSignal,
                  partnerInbox: _systemNotices,
                  partnerApprovalUnread:
                      (_systemNotices?.summary.partnerUnreadCount ?? 0) > 0,
                  onPartnerViewed: () =>
                      unawaited(_systemNotices?.acknowledgePartnerApproval()),
                  onOpenAssets: widget.onOpenAssets,
                  onOpenEditProfile: widget.onOpenEditProfile,
                  onOpenPersonalQr: widget.onOpenPersonalQr,
                  onOpenSettings: widget.onOpenSettings,
                  onOpenOrders: widget.onOpenOrders,
                  onOpenReservations: widget.onOpenReservations,
                  onSessionResetRequested: widget.onSessionResetRequested,
                  coverStore: widget.profileCoverStore,
                ),
              ],
            ),
            if (_shellState == AppShellDemoState.offline)
              _OfflineBanner(
                onDismissed: () =>
                    setState(() => _shellState = AppShellDemoState.ready),
              ),
            if (_shellState == AppShellDemoState.sessionTransition)
              _ShellTransitionOverlay(
                key: const ValueKey('shell-session-transition'),
                icon: Icons.lock_reset_rounded,
                title: '正在安全退出',
                message: '本地会话与页面状态将被清理，然后返回手机号登录。',
                actionLabel: '返回登录',
                onAction: widget.onSessionResetRequested,
              ),
            if (_shellState == AppShellDemoState.membershipTransition)
              _ShellTransitionOverlay(
                key: const ValueKey('shell-membership-transition'),
                icon: Icons.verified_user_outlined,
                title: '会员状态已更新',
                message: '当前业务页面已停止使用，请返回会员审核状态页查看。',
                actionLabel: '查看审核状态',
                onAction: widget.onMembershipReviewRequested,
              ),
          ],
        ),
        bottomNavigationBar: IgnorePointer(
          ignoring: _navigationLocked,
          child: _LegacyBottomBar(
            selectedIndex: _selectedIndex,
            storageUnread: _storageAttention?.unread == true,
            profileUnread:
                (_systemNotices?.summary.partnerUnreadCount ?? 0) > 0,
            messageUnreadCount:
                _systemNotificationsUnread +
                _friendConversationUnread +
                _pendingFriendRequests,
            destinations: _destinations,
            onSelected: _selectDestination,
          ),
        ),
      ),
    );
  }

  bool get _navigationLocked =>
      _shellState == AppShellDemoState.sessionTransition ||
      _shellState == AppShellDemoState.membershipTransition;

  void _selectDestination(int index) {
    if (_navigationLocked) return;
    if (index == 1) _refreshSystem();
    if (_selectedIndex != index) {
      setState(() => _selectedIndex = index);
      return;
    }

    if (index == 1 && _messagesPageIndex != 1) {
      setState(() => _messagesPageIndex = 1);
      return;
    }
    if (index == 0) {
      setState(() => _homeReselectSignal += 1);
    }
    if (index == 4) {
      setState(() => _profileReselectSignal += 1);
    }
    widget.onDestinationReselected?.call(index);
  }

  void _showIntent(String label) {
    KingNotice.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('已生成$label；目标 UI 将在对应页面批次接入。')));
  }

  Future<void> _openSystemNotifications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (_) => SystemNotificationsPage(
          demo: !widget.realChat,
          controller: _systemNotices,
          onOpenTarget: (target) {
            if (target['kind'] == 'order') {
              Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => MemberOrdersPage(
                    orderRef: target['reference'],
                    onBack: () => Navigator.of(context).pop(),
                  ),
                ),
              );
            } else if ({'storage', 'vouchers'}.contains(target['kind'])) {
              Navigator.of(context).pop();
              setState(() => _selectedIndex = 3);
            }
          },
          initialUnreadCount: _systemNotificationsUnread,
          onUnreadChanged: (count) {
            if (!mounted || count == _systemNotificationsUnread) return;
            setState(() => _systemNotificationsUnread = count);
          },
        ),
      ),
    );
    _refreshSystem();
  }

  void _handleContactIntent(ContactRouteIntent intent) {
    switch (intent.kind) {
      case ContactIntentKind.friendRequests:
        if (widget.realChat) {
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => FriendRequestsPage(
                realData: true,
                onOpenAddFriend: _openAddFriend,
                onOpenChat: (_) {},
              ),
            ),
          );
          return;
        }
        if (widget.onOpenFriendRequests != null) {
          widget.onOpenFriendRequests!();
          return;
        }
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            allowSnapshotting: false,
            builder: (_) => FriendRequestsPage(
              onOpenAddFriend: _openAddFriend,
              onOpenChat: (peerName) => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  allowSnapshotting: false,
                  builder: (_) => DirectChatPage(peerName: peerName),
                ),
              ),
            ),
          ),
        );
      case ContactIntentKind.addFriend:
        _openAddFriend();
      case ContactIntentKind.blacklist:
        if (!widget.realChat && widget.onOpenBlacklist != null) {
          widget.onOpenBlacklist!();
          return;
        }
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            allowSnapshotting: false,
            builder: (_) => BlacklistPage(
              realData: widget.realChat,
              onOpenAddFriend: _openAddFriend,
              onOpenUserProfile: (targetRef) {
                Navigator.of(context).push<void>(
                  MaterialPageRoute<void>(
                    allowSnapshotting: false,
                    builder: (_) => widget.realChat
                        ? PublicMemberPage(account: targetRef)
                        : UserProfilePage(
                            targetRef: targetRef,
                            initialRelationship:
                                UserProfileRelationship.blockedByMe,
                          ),
                  ),
                );
              },
            ),
          ),
        );
      case ContactIntentKind.userProfile:
        if (widget.realChat && intent.targetRef != null) {
          Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => PublicMemberPage(account: intent.targetRef!),
            ),
          );
          return;
        }
        if (widget.onOpenUserProfile != null) {
          widget.onOpenUserProfile!(intent.targetRef ?? 'contact-chenxi');
          return;
        }
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            allowSnapshotting: false,
            builder: (_) => UserProfilePage(
              targetRef: intent.targetRef ?? 'contact-chenxi',
            ),
          ),
        );
    }
  }

  void _openAddFriend() {
    if (widget.onOpenAddFriend != null) {
      widget.onOpenAddFriend!();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        allowSnapshotting: false,
        builder: (pageContext) => AddFriendPage(
          onOpenScanner: () async {
            final destination = await widget.onOpenScanner(pageContext, 1);
            if (!pageContext.mounted || destination == null) return;
            _openScannedDestination(pageContext, destination);
          },
        ),
      ),
    );
  }

  void _openScannedDestination(
    BuildContext pageContext,
    SafeScanDestination destination,
  ) {
    if (destination == SafeScanDestination.friendProfile) {
      Navigator.of(pageContext).push<void>(
        MaterialPageRoute<void>(
          allowSnapshotting: false,
          builder: (_) => const UserProfilePage(
            targetRef: 'contact-alice',
            initialRelationship: UserProfileRelationship.stranger,
          ),
        ),
      );
      return;
    }
    if (destination == SafeScanDestination.tableOrdering &&
        widget.onOpenOrdering != null) {
      widget.onOpenOrdering!();
      return;
    }
    KingNotice.of(pageContext).showSnackBar(
      SnackBar(content: Text('已生成${destination.label}安全分流意图；当前为 UI Mock。')),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner({required this.onDismissed});

  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Semantics(
          liveRegion: true,
          label: '当前网络不可用，页面状态已保留',
          child: Container(
            key: const ValueKey('shell-offline-banner'),
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
            decoration: BoxDecoration(
              color: const Color(0xF52B251E),
              border: Border.all(color: const Color(0xFF8D7A62)),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(color: Colors.black54, blurRadius: 12),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 20),
                const SizedBox(width: 9),
                const Flexible(child: Text('网络不可用，当前页面状态已保留')),
                const SizedBox(width: 4),
                IconButton(
                  key: const ValueKey('shell-offline-dismiss'),
                  tooltip: '关闭网络提示',
                  onPressed: onDismissed,
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellTransitionOverlay extends StatelessWidget {
  const _ShellTransitionOverlay({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0xF0000000),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 64, color: const Color(0xFFD4BEA0)),
                  const SizedBox(height: 18),
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: onAction, child: Text(actionLabel)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegacyBottomBar extends StatelessWidget {
  const _LegacyBottomBar({
    required this.selectedIndex,
    required this.messageUnreadCount,
    this.storageUnread = false,
    this.profileUnread = false,
    required this.destinations,
    required this.onSelected,
  });

  final int selectedIndex;
  final int messageUnreadCount;
  final bool storageUnread, profileUnread;
  final List<_ShellDestination> destinations;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final unit = constraints.maxWidth / 750;
      final barHeight = 120 * unit - 1;
      // Match the capsule's side margin when the navigation bar is hidden.
      // Retain the existing clearance when a system safe area is larger.
      final sideGap = constraints.maxWidth * 0.05;
      final bottomGap = (MediaQuery.paddingOf(context).bottom + 8 * unit).clamp(
        sideGap,
        double.infinity,
      );
      // Share the legacy indicator centers with the icon hit areas.
      double centerFor(int index) =>
          [60, 195, 330, 465, 598][index] * unit * 675 / 660;
      return SizedBox(
        height: 30 * unit + barHeight + bottomGap,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0xDD000000),
                        Colors.black,
                      ],
                      stops: [0, 0.5, 0.86],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: 30 * unit),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(barHeight / 2),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: SizedBox(
                      key: const ValueKey('shell-bottom-bar'),
                      width: 675 * unit,
                      height: barHeight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(barHeight / 2),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0x80503A25),
                              Color(0x702D2015),
                              Color(0x80433222),
                            ],
                            stops: [0, 0.48, 1],
                          ),
                        ),
                        child: Stack(
                          children: [
                            AnimatedPositioned(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 300),
                              curve: Curves.ease,
                              left: centerFor(selectedIndex) - 40 * unit,
                              top: (barHeight - 80 * unit) / 2,
                              width: 80 * unit,
                              height: 80 * unit,
                              child: const IgnorePointer(
                                child: DecoratedBox(
                                  key: ValueKey('shell-nav-indicator'),
                                  decoration: BoxDecoration(
                                    color: Color(0x70000000),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                            for (
                              var index = 0;
                              index < destinations.length;
                              index++
                            )
                              Positioned(
                                left: centerFor(index) - 61.2 * unit,
                                top: 0,
                                width: 122.4 * unit,
                                height: barHeight,
                                child: _LegacyNavItem(
                                  destination: destinations[index],
                                  selected: selectedIndex == index,
                                  center: index == 2,
                                  unreadDot:
                                      (index == 3 && storageUnread) ||
                                      (index == 4 && profileUnread),
                                  unreadDotKey: ValueKey(
                                    index == 4
                                        ? 'shell-profile-unread-dot'
                                        : 'shell-storage-unread-dot',
                                  ),
                                  unit: unit,
                                  unreadCount: index == 1
                                      ? messageUnreadCount
                                      : 0,
                                  onTap: () => onSelected(index),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _LegacyNavItem extends StatelessWidget {
  const _LegacyNavItem({
    required this.destination,
    required this.selected,
    required this.center,
    required this.unit,
    required this.unreadCount,
    this.unreadDot = false,
    this.unreadDotKey,
    required this.onTap,
  });

  final _ShellDestination destination;
  final bool selected;
  final bool center;
  final double unit;
  final int unreadCount;
  final bool unreadDot;
  final Key? unreadDotKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final asset = selected ? destination.selectedAsset : destination.asset;
    final unreadSemantics = unreadCount > 0
        ? '，${unreadCount > 99 ? '99 条以上' : '$unreadCount 条'}未读'
        : '';
    return Semantics(
      selected: selected,
      button: true,
      label: '${destination.label}，标签$unreadSemantics${selected ? '，已选中' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: SizedBox(
            width: 80 * unit,
            height: 80 * unit,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (center)
                  Container(
                    key: ValueKey(selected ? 'content-plus' : 'content-heart'),
                    width: 70 * unit,
                    height: 49 * unit,
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFFEA405B) : Colors.white,
                      borderRadius: BorderRadius.circular(12 * unit),
                    ),
                    alignment: Alignment.center,
                    child: selected
                        ? Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 38 * unit,
                          )
                        : Image.asset(
                            'assets/legacy/navigation/content-heart.png',
                            width: 32 * unit,
                            height: 32 * unit,
                          ),
                  )
                else
                  Image.asset(
                    'assets/legacy/navigation/$asset',
                    key: ValueKey('nav-icon-${destination.label}'),
                    width: 50 * unit,
                    height: 35 * unit,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                if (unreadDot)
                  Positioned(
                    top: 8 * unit,
                    right: 10 * unit,
                    child: Container(
                      key: unreadDotKey,
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE84848),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                if (unreadCount > 0)
                  Positioned(
                    top: 8 * unit,
                    right: 8 * unit,
                    child: ExcludeSemantics(
                      child: Container(
                        key: const ValueKey('shell-message-unread-badge'),
                        constraints: const BoxConstraints(
                          minWidth: 14,
                          minHeight: 14,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE84848),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          unreadCount > 99 ? '99' : '$unreadCount',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 8.5,
                            height: 1,
                            leadingDistribution: TextLeadingDistribution.even,
                            letterSpacing: 0,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellDestination {
  const _ShellDestination(this.label, this.asset, this.selectedAsset);

  final String label;
  final String asset;
  final String selectedAsset;
}
