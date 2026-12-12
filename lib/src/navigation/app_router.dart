import '../features/club/presentation/together_entry_page.dart';
import '../features/club/presentation/together_activity_page.dart';
import '../features/club/data/together_activity_invite.dart';
import '../features/club/presentation/member_activity_records_page.dart';
import '../features/commerce/presentation/live_order_payment_page.dart';
import '../features/commerce/data/ordering_order_repository.dart';
import '../features/commerce/presentation/managed_tables_page.dart';
import '../features/commerce/presentation/daily_table_settings_page.dart';
import '../features/commerce/data/table_management_repository.dart';
import '../features/commerce/data/commerce_endpoint.dart';
import '../features/commerce/data/ordering_table_repository.dart';
import '../features/commerce/data/ordering_catalog_repository.dart';

import 'package:kingclub/src/core/design_system/king_notice.dart';
import 'package:kingclub/src/core/design_system/king_back_gesture.dart';

import '../features/scanner/presentation/member_scanner_page.dart';
import '../features/commerce/presentation/table_ordering_entry_page.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../features/auth/data/auth_repository_provider.dart';
import '../core/session/secure_session_store.dart';

import '../features/auth/presentation/auth_bootstrap_page.dart';
import '../features/auth/presentation/legacy_welcome_page.dart';
import '../features/auth/presentation/welcome_video_background.dart';
import '../features/auth/presentation/mobile_login_page.dart';
import '../features/auth/presentation/sms_verification_page.dart';
import '../features/auth/presentation/terms_consent_page.dart';
import '../features/club/presentation/aa_positioning_card_page.dart';
import '../features/club/presentation/admission_ticket_page.dart';
import '../features/club/presentation/reservation_discovery_page.dart';
import '../features/commerce/presentation/member_orders_page.dart';
import '../features/commerce/data/fake_commerce_repository.dart';
import '../features/commerce/presentation/order_center_page.dart';
import '../features/commerce/presentation/payment_result_page.dart';
import '../features/commerce/presentation/scan_ordering_cart_page.dart';
import '../features/commerce/presentation/scan_order_confirmation_page.dart';
import '../features/contacts/presentation/blacklist_page.dart';
import '../features/contacts/presentation/friend_remark_page.dart';
import '../features/contacts/presentation/friendship_pages.dart';
import '../features/contacts/presentation/relationship_permissions_page.dart';
import '../features/contacts/presentation/send_friend_request_page.dart';
import '../features/contacts/presentation/user_profile_page.dart';
import '../features/membership_wallet/presentation/asset_ledger_page.dart';
import '../features/membership_wallet/presentation/member_balance_page.dart';
import '../features/profile_settings/presentation/edit_profile_page.dart';
import '../features/profile_settings/data/profile_cover_store.dart';
import '../features/profile_settings/presentation/about_legal_page.dart';
import '../features/profile_settings/presentation/account_deletion_page.dart';
import '../features/profile_settings/presentation/payment_security_page.dart';
import '../features/profile_settings/presentation/personal_qr_page.dart';
import '../features/profile_settings/presentation/settings_page.dart';
import '../features/onboarding/presentation/drink_event_preferences_page.dart';
import '../features/onboarding/presentation/membership_image_submission_page.dart';
import '../features/onboarding/presentation/membership_review_status_page.dart';
import '../features/onboarding/presentation/real_name_adult_verification_page.dart';
import '../features/onboarding/presentation/real_membership_status_page.dart';
import '../features/onboarding/presentation/style_music_preferences_page.dart';
import '../features/onboarding/data/real_identity_repository.dart';
import '../features/scanner/presentation/safe_scanner_page.dart';
import '../features/shell/presentation/app_shell_page.dart';
import 'live_feature_gate.dart';
import 'unavailable_feature_page.dart';

part 'app_router.g.dart';

FakeCommerceRepository _commerce(BuildContext context) =>
    ProviderScope.containerOf(
      context,
      listen: false,
    ).read(fakeCommerceRepositoryProvider);

Future<void> _clearCommerceAndLogin(BuildContext context) async {
  _commerce(context).clear();
  ProviderScope.containerOf(
    context,
    listen: false,
  ).read(authenticatedMemberProvider.notifier).clear();
  final repository = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(authRepositoryProvider);
  if (repository is RealAuthRepository) {
    await repository.clearLocalSession();
  } else {
    await SecureSessionStore().clearSession();
  }
  if (!context.mounted) return;
  const MobileLoginRoute().go(context);
}

Future<void> _continueRealRegistration(
  BuildContext context, {
  bool fromCover = false,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final repository = container.read(authRepositoryProvider);
  if (fromCover &&
      repository is RealAuthRepository &&
      container.read(authenticatedMemberProvider)?.needsIdentity == true) {
    await _clearCommerceAndLogin(context);
    return;
  }
  if (repository is RealAuthRepository &&
      !await repository.canResumeWithoutSms()) {
    container.read(authenticatedMemberProvider.notifier).clear();
    if (context.mounted) const MobileLoginRoute().go(context);
    return;
  }
  if (!context.mounted) return;
  final member = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(authenticatedMemberProvider);
  const args = OnboardingFlowRouteArgs('real-registration');
  if (member == null) {
    const AuthBootstrapRoute().go(context);
  } else if (member.canEnterApp) {
    const AppShellRoute().go(context);
  } else if (member.needsIdentity) {
    const RealNameAdultVerificationRoute(args).go(context);
  } else if (member.needsImages) {
    const MembershipImageSubmissionRoute(args).go(context);
  } else if (member.needsPreferences) {
    var step = 3;
    try {
      final draft = await container
          .read(realIdentityRepositoryProvider)
          .preferences();
      step = (draft['step'] as num?)?.toInt() ?? 3;
    } catch (_) {
      /* The preferences page exposes a retry if loading fails. */
    }
    if (!context.mounted) return;
    if (step == 4) {
      const DrinkEventPreferencesRoute(args).go(context);
    } else {
      const StyleMusicPreferencesRoute(args).go(context);
    }
  } else {
    const MembershipReviewStatusRoute(args).go(context);
  }
}

Page<void> _authFlowPage({
  required GoRouterState state,
  required Widget child,
}) {
  return MaterialPage<void>(
    key: state.pageKey,
    allowSnapshotting: false,
    child: child,
  );
}

Page<void> _horizontalEntryPage({
  required GoRouterState state,
  required Widget child,
}) => MaterialPage<void>(
  key: state.pageKey,
  allowSnapshotting: false,
  child: child,
);
Page<void> _bottomUpPage({
  required GoRouterState state,
  required Widget child,
}) => MaterialPage<void>(
  key: state.pageKey,
  allowSnapshotting: false,
  child: child,
);

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  const previewLocation = String.fromEnvironment(
    'KINGCLUB_INITIAL_LOCATION',
    defaultValue: '/auth/bootstrap',
  );
  String? pendingInvitation;
  late final GoRouter router;
  router = GoRouter(
    initialLocation:
        previewLocation == '/auth/bootstrap' &&
            ref.read(authenticatedMemberProvider)?.canEnterApp == true
        ? '/home'
        : previewLocation,
    routes: [
      ...$appRoutes,
      GoRoute(
        path: '/v1/:activityRef',
        redirect: (_, state) {
          pendingInvitation = TogetherActivityInvite.fromMessage(
            state.uri.toString(),
          )?.ref;
          return '/home';
        },
      ),
      GoRoute(
        path: '/feature-unavailable',
        pageBuilder: (context, state) => MaterialPage<void>(
          key: state.pageKey,
          allowSnapshotting: false,
          child: UnavailableFeaturePage(
            feature: UnavailableLiveFeature.values.firstWhere(
              (feature) => feature.name == state.uri.queryParameters['feature'],
              orElse: () => UnavailableLiveFeature.ordering,
            ),
            onBack: () => context.canPop()
                ? context.pop()
                : const AppShellRoute().go(context),
          ),
        ),
      ),
    ],
    observers: [welcomeMediaRouteObserver],
    redirect: (context, state) {
      final realMode = ref.read(authRepositoryProvider) is RealAuthRepository;
      final member = ref.read(authenticatedMemberProvider);
      // Guard before constructing typed routes (including direct/deep links).
      // Real builds must not fall back to demo business even before login loads.
      final blocked = unavailableLiveFeature(
        state.uri,
        liveMode:
            kingclubApiBaseUrl.isNotEmpty ||
            realMode ||
            member?.isRealSession == true,
        hasLiveOrderingContext:
            state.extra is FakeOrderingQuote &&
            (state.extra as FakeOrderingQuote).orderingContext != null,
      );
      if (blocked != null) {
        return Uri(
          path: '/feature-unavailable',
          queryParameters: {'feature': blocked.name},
        ).toString();
      }
      if (realMode &&
          member != null &&
          (member.canEnterApp ||
              member.needsImages ||
              member.needsPreferences) &&
          {'/auth/mobile', '/onboarding/identity'}.contains(state.uri.path)) {
        return '/auth/bootstrap';
      }
      if (realMode &&
          state.uri.path == '/home' &&
          ref.read(authenticatedMemberProvider)?.canEnterApp != true) {
        return '/auth/bootstrap';
      }
      if (state.uri.path == '/home' &&
          pendingInvitation != null &&
          member?.canEnterApp == true) {
        final activityRef = pendingInvitation!;
        pendingInvitation = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navigator = router.routerDelegate.navigatorKey.currentState;
          if (navigator?.mounted == true) {
            openInvitedTogetherActivity(navigator!.context, activityRef);
          }
        });
      }
      return null;
    },
  );
  ref.onDispose(router.dispose);
  return router;
}

@TypedGoRoute<AuthBootstrapRoute>(path: '/auth/bootstrap')
class AuthBootstrapRoute extends GoRouteData with $AuthBootstrapRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AuthBootstrapRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    return _ControlledRouteBackScope(
      swipeBack: false,
      onBack: () {},
      child: AuthBootstrapPage(
        onReauthenticate: () => const MobileLoginRoute().go(context),
        onOpenTerms: () =>
            TermsConsentRoute(const ConsentRouteArgs(AgreementKind.terms))
                .push<void>(context),
        onOpenPrivacy: () =>
            TermsConsentRoute(const ConsentRouteArgs(AgreementKind.privacy))
                .push<void>(context),
        onAnonymous: () => const LegacyWelcomeRoute().go(context),
        onAuthenticated: () {
          if (ProviderScope.containerOf(
            context,
            listen: false,
          ).read(authRepositoryProvider) is RealAuthRepository) {
            _continueRealRegistration(context, fromCover: true);
          } else {
            const AppShellRoute().go(context);
          }
        },
      ),
    );
  }
}

@TypedGoRoute<LegacyWelcomeRoute>(path: '/auth/welcome')
class LegacyWelcomeRoute extends GoRouteData with $LegacyWelcomeRoute {
  const LegacyWelcomeRoute();

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        swipeBack: false,
        onBack: SystemNavigator.pop,
        child: LegacyWelcomePage(
          onNext: () {
            final member = ProviderScope.containerOf(
              context,
              listen: false,
            ).read(authenticatedMemberProvider);
            if (member?.isRealSession == true) {
              _continueRealRegistration(context, fromCover: true);
            } else {
              const MobileLoginRoute().push<void>(context);
            }
          },
          onOpenTerms: () =>
              TermsConsentRoute(const ConsentRouteArgs(AgreementKind.terms))
                  .push<void>(context),
          onOpenPrivacy: () =>
              TermsConsentRoute(const ConsentRouteArgs(AgreementKind.privacy))
                  .push<void>(context),
        ),
      ),
    );
  }
}

@TypedGoRoute<MobileLoginRoute>(path: '/auth/mobile')
class MobileLoginRoute extends GoRouteData with $MobileLoginRoute {
  const MobileLoginRoute();

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() => context.canPop()
        ? context.pop()
        : const LegacyWelcomeRoute().go(context);
    return _horizontalEntryPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: MobileLoginPage(
          onBack: back,
          onRegistrationStatus: () => _continueRealRegistration(context),
          onAuthenticatedMember: () => const AppShellRoute().go(context),
          onVerified: (flowId) =>
              RealNameAdultVerificationRoute(OnboardingFlowRouteArgs(flowId))
                  .push<void>(context),
        ),
      ),
    );
  }
}

class LoginFlowRouteArgs {
  const LoginFlowRouteArgs(this.flowId);

  final String flowId;
}

@TypedGoRoute<SmsCodeRoute>(path: '/auth/code')
class SmsCodeRoute extends GoRouteData with $SmsCodeRoute {
  const SmsCodeRoute(this.$extra);

  final LoginFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() =>
        context.canPop() ? context.pop() : const MobileLoginRoute().go(context);
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: SmsVerificationPage(
          flowId: $extra.flowId,
          onBack: back,
          onAuthenticatedMember: () => const AppShellRoute().go(context),
          onVerified: (flowId) =>
              RealNameAdultVerificationRoute(OnboardingFlowRouteArgs(flowId))
                  .push<void>(context),
        ),
      ),
    );
  }
}

class ConsentRouteArgs {
  const ConsentRouteArgs(this.initialAgreement);

  final AgreementKind initialAgreement;
}

@TypedGoRoute<TermsConsentRoute>(path: '/auth/consent')
class TermsConsentRoute extends GoRouteData with $TermsConsentRoute {
  const TermsConsentRoute(this.$extra);

  final ConsentRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    return _bottomUpPage(
      state: state,
      child: TermsConsentPage(
        initialAgreement: $extra.initialAgreement,
        onClose: () => context.pop(),
      ),
    );
  }
}

class OnboardingFlowRouteArgs {
  const OnboardingFlowRouteArgs(this.flowId);

  final String flowId;
}

@TypedGoRoute<RealNameAdultVerificationRoute>(path: '/onboarding/identity')
class RealNameAdultVerificationRoute extends GoRouteData
    with $RealNameAdultVerificationRoute {
  const RealNameAdultVerificationRoute(this.$extra);

  final OnboardingFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() =>
        context.canPop() ? context.pop() : const MobileLoginRoute().go(context);
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: RealNameAdultVerificationPage(
          flowId: $extra.flowId,
          onBack: back,
          onNext: () {
            if ($extra.flowId == 'real-registration') {
              _continueRealRegistration(context);
            } else {
              MembershipImageSubmissionRoute($extra).push<void>(context);
            }
          },
          onInvalidFlow: () => $extra.flowId == 'real-registration'
              ? _continueRealRegistration(context)
              : const MobileLoginRoute().go(context),
        ),
      ),
    );
  }
}

@TypedGoRoute<MembershipImageSubmissionRoute>(path: '/onboarding/images')
class MembershipImageSubmissionRoute extends GoRouteData
    with $MembershipImageSubmissionRoute {
  const MembershipImageSubmissionRoute(this.$extra);

  final OnboardingFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() => $extra.flowId == 'real-registration'
        ? const LegacyWelcomeRoute().go(context)
        : context.canPop()
        ? context.pop()
        : RealNameAdultVerificationRoute($extra).go(context);
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: MembershipImageSubmissionPage(
          onSwitchMobile: $extra.flowId == 'real-registration'
              ? () => _clearCommerceAndLogin(context)
              : null,
          flowId: $extra.flowId,
          onBack: back,
          onNext: () => $extra.flowId == 'real-registration'
              ? _continueRealRegistration(context)
              : MembershipReviewStatusRoute($extra).push<void>(context),
          onInvalidFlow: () => $extra.flowId == 'real-registration'
              ? _continueRealRegistration(context)
              : const MobileLoginRoute().go(context),
        ),
      ),
    );
  }
}

@TypedGoRoute<StyleMusicPreferencesRoute>(path: '/onboarding/style-music')
class StyleMusicPreferencesRoute extends GoRouteData
    with $StyleMusicPreferencesRoute {
  const StyleMusicPreferencesRoute(this.$extra);

  final OnboardingFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() => context.canPop()
        ? context.pop()
        : MembershipImageSubmissionRoute($extra).go(context);
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: StyleMusicPreferencesPage(
          flowId: $extra.flowId,
          onBack: back,
          onNext: () => DrinkEventPreferencesRoute($extra).push<void>(context),
          onInvalidFlow: () => $extra.flowId == 'real-registration'
              ? _continueRealRegistration(context)
              : const MobileLoginRoute().go(context),
        ),
      ),
    );
  }
}

@TypedGoRoute<DrinkEventPreferencesRoute>(path: '/onboarding/drink-events')
class DrinkEventPreferencesRoute extends GoRouteData
    with $DrinkEventPreferencesRoute {
  const DrinkEventPreferencesRoute(this.$extra);

  final OnboardingFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    void back() => context.canPop()
        ? context.pop()
        : StyleMusicPreferencesRoute($extra).go(context);
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        onBack: back,
        child: DrinkEventPreferencesPage(
          flowId: $extra.flowId,
          onBack: back,
          onSubmitted: () => $extra.flowId == 'real-registration'
              ? MembershipReviewStatusRoute($extra).go(context)
              : MembershipReviewStatusRoute($extra).push<void>(context),
          onInvalidFlow: () => $extra.flowId == 'real-registration'
              ? _continueRealRegistration(context)
              : const MobileLoginRoute().go(context),
        ),
      ),
    );
  }
}

@TypedGoRoute<MembershipReviewStatusRoute>(path: '/onboarding/review')
class MembershipReviewStatusRoute extends GoRouteData
    with $MembershipReviewStatusRoute {
  const MembershipReviewStatusRoute(this.$extra);

  final OnboardingFlowRouteArgs $extra;

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) {
    if ($extra.flowId == 'real-registration') {
      return _authFlowPage(
        state: state,
        child: _ControlledRouteBackScope(
          onBack: () => const MobileLoginRoute().go(context),
          child: RealMembershipStatusPage(
            onImages: () => MembershipImageSubmissionRoute($extra).go(context),
            onApproved: () => const AppShellRoute().go(context),
            onIdentity: () =>
                RealNameAdultVerificationRoute($extra).go(context),
            onBack: () => const MobileLoginRoute().go(context),
          ),
        ),
      );
    }
    return _authFlowPage(
      state: state,
      child: _ControlledRouteBackScope(
        swipeBack: false,
        onBack: SystemNavigator.pop,
        child: MembershipReviewStatusPage(
          flowId: $extra.flowId,
          onApproved: () => const AppShellRoute().go(context),
          onFixImages: () => context.canPop()
              ? context.pop()
              : MembershipImageSubmissionRoute($extra).go(context),
          onExit: () => const MobileLoginRoute().go(context),
          onInvalidFlow: () => const MobileLoginRoute().go(context),
        ),
      ),
    );
  }
}

class _ControlledRouteBackScope extends StatelessWidget {
  const _ControlledRouteBackScope({
    required this.onBack,
    required this.child,
    this.swipeBack = true,
  });

  final VoidCallback onBack;
  final Widget child;
  final bool swipeBack;

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onBack();
      },
      child: KingEdgeBackGesture(
        enabled: swipeBack,
        allowRoot: true,
        child: child,
      ),
    );
  }
}

@TypedGoRoute<AppShellRoute>(path: '/home')
class AppShellRoute extends GoRouteData with $AppShellRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AppShellRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => AppShellPage(
    realChat:
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(authenticatedMemberProvider)?.isRealSession ==
        true,
    profileCoverStore: LocalProfileCoverStore.instance,
    onOpenTogether: () => const AaReservationsRoute().push<void>(context),
    onOpenParty: () => const VipPartyRoute().push<void>(context),
    onOpenOrdering: () => const ScanOrderingCartRoute().push<void>(context),
    onOpenAssets: (type) => AssetLedgerRoute(type).push<void>(context),
    onOpenEditProfile: (nickname, signature, coverAsset) =>
        EditProfileRoute(EditProfileRouteArgs(nickname, signature, coverAsset))
            .push<EditableProfileResult>(context),
    onOpenPersonalQr: () => const PersonalQrRoute().push<void>(context),
    onOpenSettings: () => const SettingsRoute().push<void>(context),
    onOpenOrders: () => const OrderCenterRoute().push<void>(context),
    onOpenReservations: () =>
        const MemberActivityReservationsRoute().push<void>(context),
    onOpenFriendRequests: () => const FriendRequestsRoute().push<void>(context),
    onOpenAddFriend: () => const AddFriendRoute().push<void>(context),
    onOpenBlacklist: () => const BlacklistRoute().push<void>(context),
    onOpenUserProfile: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onOpenContentAuthor: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
    onOpenScanner: (shellContext, originIndex) =>
        SafeScannerRoute(ScannerRouteArgs(originIndex))
            .push<SafeScanDestination>(shellContext),
  );
}

@TypedGoRoute<ContentFeedRoute>(path: '/discover')
class ContentFeedRoute extends GoRouteData with $ContentFeedRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const ContentFeedRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => AppShellPage(
    realChat:
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(authenticatedMemberProvider)?.isRealSession ==
        true,
    profileCoverStore: LocalProfileCoverStore.instance,
    initialIndex: 2,
    onOpenTogether: () => const AaReservationsRoute().push<void>(context),
    onOpenParty: () => const VipPartyRoute().push<void>(context),
    onOpenOrdering: () => const ScanOrderingCartRoute().push<void>(context),
    onOpenAssets: (type) => AssetLedgerRoute(type).push<void>(context),
    onOpenEditProfile: (nickname, signature, coverAsset) =>
        EditProfileRoute(EditProfileRouteArgs(nickname, signature, coverAsset))
            .push<EditableProfileResult>(context),
    onOpenPersonalQr: () => const PersonalQrRoute().push<void>(context),
    onOpenSettings: () => const SettingsRoute().push<void>(context),
    onOpenOrders: () => const OrderCenterRoute().push<void>(context),
    onOpenReservations: () =>
        const MemberActivityReservationsRoute().push<void>(context),
    onOpenFriendRequests: () => const FriendRequestsRoute().push<void>(context),
    onOpenAddFriend: () => const AddFriendRoute().push<void>(context),
    onOpenBlacklist: () => const BlacklistRoute().push<void>(context),
    onOpenUserProfile: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onOpenContentAuthor: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
    onOpenScanner: (shellContext, originIndex) =>
        SafeScannerRoute(ScannerRouteArgs(originIndex))
            .push<SafeScanDestination>(shellContext),
  );
}

@TypedGoRoute<ContactsRoute>(path: '/messages/contacts')
class ContactsRoute extends GoRouteData with $ContactsRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const ContactsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => AppShellPage(
    realChat:
        ProviderScope.containerOf(
          context,
          listen: false,
        ).read(authenticatedMemberProvider)?.isRealSession ==
        true,
    profileCoverStore: LocalProfileCoverStore.instance,
    initialIndex: 1,
    onOpenTogether: () => const AaReservationsRoute().push<void>(context),
    onOpenParty: () => const VipPartyRoute().push<void>(context),
    onOpenOrdering: () => const ScanOrderingCartRoute().push<void>(context),
    onOpenAssets: (type) => AssetLedgerRoute(type).push<void>(context),
    onOpenEditProfile: (nickname, signature, coverAsset) =>
        EditProfileRoute(EditProfileRouteArgs(nickname, signature, coverAsset))
            .push<EditableProfileResult>(context),
    onOpenPersonalQr: () => const PersonalQrRoute().push<void>(context),
    onOpenSettings: () => const SettingsRoute().push<void>(context),
    onOpenOrders: () => const OrderCenterRoute().push<void>(context),
    onOpenReservations: () =>
        const MemberActivityReservationsRoute().push<void>(context),
    onOpenFriendRequests: () => const FriendRequestsRoute().push<void>(context),
    onOpenAddFriend: () => const AddFriendRoute().push<void>(context),
    onOpenBlacklist: () => const BlacklistRoute().push<void>(context),
    onOpenUserProfile: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onOpenContentAuthor: (targetRef) =>
        UserProfileRoute(UserProfileRouteArgs(targetRef)).push<void>(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
    onOpenScanner: (shellContext, originIndex) =>
        SafeScannerRoute(ScannerRouteArgs(originIndex))
            .push<SafeScanDestination>(shellContext),
  );
}

@TypedGoRoute<AddFriendRoute>(path: '/social/add')
class AddFriendRoute extends GoRouteData with $AddFriendRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AddFriendRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => AddFriendPage(
    onBack: () => context.pop(),
    onOpenPersonalQr: () => const PersonalQrRoute().push<void>(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
    onOpenScanner: () async {
      final destination = await SafeScannerRoute(const ScannerRouteArgs(1))
          .push<SafeScanDestination>(context);
      if (destination == SafeScanDestination.friendProfile && context.mounted) {
        await UserProfileRoute(
          const UserProfileRouteArgs(
            'contact-alice',
            relationship: UserProfileRelationship.stranger,
          ),
        ).push<void>(context);
      }
    },
  );
}

@TypedGoRoute<FriendRequestsRoute>(path: '/social/requests')
class FriendRequestsRoute extends GoRouteData with $FriendRequestsRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const FriendRequestsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => FriendRequestsPage(
    onBack: () => context.pop(),
    onOpenAddFriend: () => const AddFriendRoute().push<void>(context),
    onOpenChat: (peerName) => KingNotice.of(context)
        .showSnackBar(SnackBar(content: Text('已打开与 $peerName 的 Fake 会话入口'))),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

class UserProfileRouteArgs {
  const UserProfileRouteArgs(
    this.targetRef, {
    this.relationship = UserProfileRelationship.friend,
  });

  final String targetRef;
  final UserProfileRelationship relationship;
}

@TypedGoRoute<UserProfileRoute>(path: '/social/profile')
class UserProfileRoute extends GoRouteData with $UserProfileRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const UserProfileRoute(this.$extra);

  final UserProfileRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) => UserProfilePage(
    targetRef: $extra.targetRef,
    initialRelationship: $extra.relationship,
    onBack: () => context.pop(),
    onOpenSelfProfile: () => const AppShellRoute().go(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

class SendFriendRequestRouteArgs {
  const SendFriendRequestRouteArgs(this.targetRef, this.targetName);

  final String targetRef;
  final String targetName;
}

@TypedGoRoute<SendFriendRequestRoute>(path: '/social/request/send')
class SendFriendRequestRoute extends GoRouteData with $SendFriendRequestRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const SendFriendRequestRoute(this.$extra);

  final SendFriendRequestRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      SendFriendRequestPage(
        targetRef: $extra.targetRef,
        targetName: $extra.targetName,
        onBack: () => context.pop(),
        onSent: () => context.pop(),
        onSessionResetRequested: () => _clearCommerceAndLogin(context),
      );
}

class FriendRemarkRouteArgs {
  const FriendRemarkRouteArgs(
    this.targetRef,
    this.initialRemark,
    this.signature,
  );

  final String targetRef;
  final String initialRemark;
  final String signature;
}

@TypedGoRoute<FriendRemarkRoute>(path: '/social/friend/remark')
class FriendRemarkRoute extends GoRouteData with $FriendRemarkRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const FriendRemarkRoute(this.$extra);

  final FriendRemarkRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) => FriendRemarkPage(
    targetRef: $extra.targetRef,
    initialRemark: $extra.initialRemark,
    signature: $extra.signature,
    onBack: () => context.pop(),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

class RelationshipPermissionsRouteArgs {
  const RelationshipPermissionsRouteArgs(this.targetRef, this.displayName);

  final String targetRef;
  final String displayName;
}

@TypedGoRoute<RelationshipPermissionsRoute>(path: '/social/friend/permissions')
class RelationshipPermissionsRoute extends GoRouteData
    with $RelationshipPermissionsRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const RelationshipPermissionsRoute(this.$extra);

  final RelationshipPermissionsRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      RelationshipPermissionsPage(
        targetRef: $extra.targetRef,
        displayName: $extra.displayName,
        onBack: () => context.pop(),
        onSessionResetRequested: () => _clearCommerceAndLogin(context),
      );
}

@TypedGoRoute<BlacklistRoute>(path: '/social/blacklist')
class BlacklistRoute extends GoRouteData with $BlacklistRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const BlacklistRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => BlacklistPage(
    onBack: () => context.pop(),
    onOpenAddFriend: () => const AddFriendRoute().push<void>(context),
    onOpenUserProfile: (targetRef) => UserProfileRoute(
      UserProfileRouteArgs(
        targetRef,
        relationship: UserProfileRelationship.blockedByMe,
      ),
    ).push<void>(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

class ScannerRouteArgs {
  const ScannerRouteArgs(this.originIndex);

  final int originIndex;
}

@TypedGoRoute<SafeScannerRoute>(path: '/scan')
class SafeScannerRoute extends GoRouteData with $SafeScannerRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const SafeScannerRoute(this.$extra);

  final ScannerRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      kingclubApiBaseUrl.isNotEmpty
      ? const MemberScannerPage()
      : SafeScannerPage(
          onClose: () => context.pop(),
          onResolved: (destination) => context.pop(destination),
        );
}

@TypedGoRoute<AaReservationsRoute>(path: '/club/aa')
class AaReservationsRoute extends GoRouteData with $AaReservationsRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AaReservationsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    void back() =>
        context.canPop() ? context.pop() : const AppShellRoute().go(context);

    return PopScope<void>(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) const AppShellRoute().go(context);
      },
      child: TogetherEntryPage(onBack: back),
    );
  }
}

@TypedGoRoute<AaPositioningCardRoute>(path: '/club/aa/positioning-card')
class AaPositioningCardRoute extends GoRouteData with $AaPositioningCardRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AaPositioningCardRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    final canPop = context.canPop();
    void back() =>
        canPop ? context.pop() : const AaReservationsRoute().go(context);

    return PopScope<void>(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) const AaReservationsRoute().go(context);
      },
      child: AaPositioningCardPage(onBack: back),
    );
  }
}

@TypedGoRoute<VipPartyRoute>(
  path: '/club/parties',
  routes: [
    TypedGoRoute<VipPartyCreateRoute>(path: 'create'),
    TypedGoRoute<VipPartyManagementRoute>(path: 'manage'),
  ],
)
class VipPartyRoute extends GoRouteData with $VipPartyRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const VipPartyRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      ReservationDiscoveryPage(onBack: () => context.pop());
}

class VipPartyCreateRoute extends GoRouteData with $VipPartyCreateRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const VipPartyCreateRoute(this.date);

  final String date;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      ReservationDiscoveryPage(onBack: () => context.pop());
}

class VipPartyManagementRoute extends GoRouteData
    with $VipPartyManagementRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const VipPartyManagementRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      MemberReservationsPage();
}

@TypedGoRoute<AdmissionTicketRoute>(path: '/club/admission')
class AdmissionTicketRoute extends GoRouteData with $AdmissionTicketRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AdmissionTicketRoute([this.$extra]);

  final FakeAdmissionRef? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      AdmissionTicketPage(admissionRef: $extra, onBack: () => context.pop());
}

@TypedGoRoute<ScanOrderingCartRoute>(path: '/commerce/ordering')
class ScanOrderingCartRoute extends GoRouteData with $ScanOrderingCartRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const ScanOrderingCartRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) {
    final tableId = state.uri.queryParameters['tableId'];
    if (state.uri.queryParameters['manage'] == '1' &&
        tableId != null &&
        const bool.fromEnvironment('KINGCLUB_TABLE_MANAGEMENT_ENABLED')) {
      final store = state.uri.queryParameters['storeRef'];
      final date = state.uri.queryParameters['businessDate'];
      final parsed = date == null ? null : DateTime.tryParse(date);
      if (store != null &&
          RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(store) &&
          date != null &&
          RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) &&
          parsed != null &&
          parsed.toIso8601String().substring(0, 10) == date &&
          kingclubCommerceApiBaseUrl.isNotEmpty) {
        return DailyTableSettingsPage(
          tableId: tableId,
          storeRef: store,
          businessDate: date,
          repository: TableManagementRepository.secure(
            kingclubCommerceApiBaseUrl,
          ),
          locale: Localizations.localeOf(context),
          onBack: () => context.canPop()
              ? context.pop()
              : const AppShellRoute().go(context),
        );
      }
    }
    if (tableId != null) {
      return TableOrderingEntryPage(
        tableId: tableId,
        tableName: state.uri.queryParameters['tableName'],
        releaseHold: kingclubCommerceApiBaseUrl.isEmpty
            ? null
            : OrderingTableRepository.secure(kingclubCommerceApiBaseUrl)
                  .leaveEmptyHold,
        resolveTable: kingclubCommerceApiBaseUrl.isEmpty
            ? null
            : (id) =>
                  OrderingTableRepository.secure(kingclubCommerceApiBaseUrl)
                      .resolve(id, shopId: state.uri.queryParameters['shopId']),
        tableManagement:
            const bool.fromEnvironment('KINGCLUB_GUEST_COUNT_ENABLED') &&
                kingclubCommerceApiBaseUrl.isNotEmpty
            ? TableManagementRepository.secure(kingclubCommerceApiBaseUrl)
            : null,
        openWalkIn: kingclubCommerceApiBaseUrl.isEmpty
            ? null
            : (entry, count, requestId) =>
                  OrderingTableRepository.secure(kingclubCommerceApiBaseUrl)
                      .resolve(
                        tableId,
                        shopId: state.uri.queryParameters['shopId'],
                        partySize: count,
                        requestId: requestId,
                        expectedBusinessDate: entry.businessDate,
                        expectedRuleRevision: entry.revision,
                      ),
        readCatalog: kingclubCommerceApiBaseUrl.isEmpty
            ? null
            : OrderingCatalogRepository.secure(kingclubCommerceApiBaseUrl).read,
        locale: Localizations.localeOf(context),
        onBack: () => context.canPop()
            ? context.pop()
            : const AppShellRoute().go(context),
        onQuoteReady: (quote) =>
            ScanOrderConfirmationRoute(quote).push<void>(context),
        onOpenOrders: () => const OrderCenterRoute().push<void>(context),
      );
    }
    return ScanOrderingCartPage(
      locale: Localizations.localeOf(context),
      onBack: () =>
          context.canPop() ? context.pop() : const AppShellRoute().go(context),
      onQuoteReady: (quote) =>
          ScanOrderConfirmationRoute(quote).push<void>(context),
      onOpenOrders: () => const OrderCenterRoute().push<void>(context),
    );
  }
}

@TypedGoRoute<ScanOrderConfirmationRoute>(path: '/commerce/ordering/confirm')
class ScanOrderConfirmationRoute extends GoRouteData
    with $ScanOrderConfirmationRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const ScanOrderConfirmationRoute([this.$extra]);

  final FakeOrderingQuote? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      $extra?.orderingContext != null
      ? LiveOrderPaymentPage(
          quote: $extra!,
          repository: OrderingOrderRepository.secure(
            kingclubCommerceApiBaseUrl,
          ),
          onBack: () => context.pop(),
        )
      : ScanOrderConfirmationPage(
          repository: _commerce(context),
          quote: $extra,
          onBack: () => context.canPop()
              ? context.pop()
              : const ScanOrderingCartRoute().go(context),
          onModify: () => context.canPop()
              ? context.pop()
              : const ScanOrderingCartRoute().go(context),
          onOrderCreated: (intent) =>
              PaymentResultRoute(FakePaymentIntentRef(intent.paymentIntentId))
                  .go(context),
          onSessionResetRequested: () => _clearCommerceAndLogin(context),
          onOpenOrders: () => const OrderCenterRoute().go(context),
        );
}

@TypedGoRoute<OrderCenterRoute>(
  path: '/commerce/orders',
  routes: [TypedGoRoute<OrderDetailRoute>(path: 'detail')],
)
class OrderCenterRoute extends GoRouteData with $OrderCenterRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const OrderCenterRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => MemberOrdersPage(
    consumptionHistory: true,
    onBack: () =>
        context.canPop() ? context.pop() : const AppShellRoute().go(context),
    onOpenOrder: (orderRef) =>
        OrderDetailRoute(FakeOrderRef(orderRef)).push<void>(context),
  );
}

@TypedGoRoute<MemberActivityReservationsRoute>(
  path: '/club/my-activity-reservations',
)
class MemberActivityReservationsRoute extends GoRouteData
    with $MemberActivityReservationsRoute {
  const MemberActivityReservationsRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      MemberActivityReservationsPage(
        onBack: () => context.canPop()
            ? context.pop()
            : const AppShellRoute().go(context),
      );
}

class OrderDetailRoute extends GoRouteData with $OrderDetailRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const OrderDetailRoute([this.$extra]);

  final FakeOrderRef? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) => MemberOrdersPage(
    orderRef: $extra?.opaqueId ?? '',
    consumptionHistory: true,
    onBack: () =>
        context.canPop() ? context.pop() : const OrderCenterRoute().go(context),
  );
}

@TypedGoRoute<PaymentResultRoute>(path: '/commerce/payment')
class PaymentResultRoute extends GoRouteData with $PaymentResultRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const PaymentResultRoute([this.$extra]);

  final FakePaymentIntentRef? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) => PaymentResultPage(
    repository: _commerce(context),
    intentRef: $extra ?? const FakePaymentIntentRef(''),
    onClose: () {
      final order = _commerce(context).payment($extra?.opaqueId ?? '');
      if (order == null) {
        const OrderCenterRoute().go(context);
      } else if (context.canPop()) {
        context.pop();
      } else {
        OrderDetailRoute(FakeOrderRef(order.id)).go(context);
      }
    },
    onOpenOrder: (orderRef) => OrderDetailRoute(orderRef).go(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

@TypedGoRoute<AssetLedgerRoute>(path: '/me/assets')
class AssetLedgerRoute extends GoRouteData with $AssetLedgerRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AssetLedgerRoute([this.$extra]);

  final AssetLedgerType? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      ($extra ?? AssetLedgerType.cashBalance) == AssetLedgerType.cashBalance
      ? MemberBalancePage(
          onBack: () => context.canPop()
              ? context.pop()
              : const AppShellRoute().go(context),
        )
      : AssetLedgerPage(
          initialType: $extra ?? AssetLedgerType.cashBalance,
          onBack: () => context.canPop()
              ? context.pop()
              : const AppShellRoute().go(context),
          onOpenOrder: (orderRef) =>
              OrderDetailRoute(orderRef).push<void>(context),
          onSessionResetRequested: () => _clearCommerceAndLogin(context),
        );
}

class EditProfileRouteArgs {
  const EditProfileRouteArgs(this.nickname, this.signature, this.coverAsset);

  final String nickname;
  final String signature;
  final String coverAsset;
}

@TypedGoRoute<EditProfileRoute>(path: '/me/edit')
class EditProfileRoute extends GoRouteData with $EditProfileRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const EditProfileRoute(this.$extra);

  final EditProfileRouteArgs $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) => EditProfilePage(
    nickname: $extra.nickname,
    signature: $extra.signature,
    coverAsset: $extra.coverAsset,
    onBack: () => context.pop(),
    onSaved: (result) => context.pop(result),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

@TypedGoRoute<PersonalQrRoute>(path: '/me/qr')
class PersonalQrRoute extends GoRouteData with $PersonalQrRoute {
  const PersonalQrRoute();

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) => PersonalQrPage(
    onBack: () =>
        context.canPop() ? context.pop() : const AppShellRoute().go(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}

@TypedGoRoute<SettingsRoute>(
  path: '/me/settings',
  routes: [
    TypedGoRoute<PaymentSecurityRoute>(path: 'payment-security'),
    TypedGoRoute<AccountDeletionRoute>(path: 'delete-account'),
    TypedGoRoute<AboutLegalRoute>(path: 'about'),
  ],
)
class SettingsRoute extends GoRouteData with $SettingsRoute {
  const SettingsRoute();

  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  @override
  Widget build(BuildContext context, GoRouterState state) => Builder(
    builder: (pageContext) => SettingsPage(
      onBack: () =>
          context.canPop() ? context.pop() : const AppShellRoute().go(context),
      onOpenPaymentSecurity: () =>
          const PaymentSecurityRoute().push<void>(context),
      onOpenAccountDeletion: () =>
          const AccountDeletionRoute().push<void>(context),
      onOpenAboutLegal: () => const AboutLegalRoute().push<void>(context),
      onOpenTableManagement:
          const bool.fromEnvironment('KINGCLUB_TABLE_MANAGEMENT_ENABLED') &&
              kingclubCommerceApiBaseUrl.isNotEmpty
          ? () => Navigator.of(pageContext).push(
              MaterialPageRoute<void>(
                builder: (_) => ManagedTablesPage(
                  repository: TableManagementRepository.secure(
                    kingclubCommerceApiBaseUrl,
                  ),
                  locale: Localizations.localeOf(pageContext),
                ),
              ),
            )
          : null,
      onLogoutCompleted: () => _clearCommerceAndLogin(context),
      onSessionResetRequested: () => _clearCommerceAndLogin(context),
    ),
  );
}

class PaymentSecurityRoute extends GoRouteData with $PaymentSecurityRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const PaymentSecurityRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      PaymentSecurityPage(
        onBack: () => context.canPop()
            ? context.pop()
            : const SettingsRoute().go(context),
        onSessionResetRequested: () => _clearCommerceAndLogin(context),
      );
}

class AccountDeletionRoute extends GoRouteData with $AccountDeletionRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AccountDeletionRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      AccountDeletionPage(
        onBack: () => context.canPop()
            ? context.pop()
            : const SettingsRoute().go(context),
        onCompleted: () => _clearCommerceAndLogin(context),
        onSessionResetRequested: () => _clearCommerceAndLogin(context),
      );
}

class AboutLegalRoute extends GoRouteData with $AboutLegalRoute {
  @override
  Page<void> buildPage(BuildContext context, GoRouterState state) =>
      MaterialPage<void>(
        key: state.pageKey,
        allowSnapshotting: false,
        child: build(context, state),
      );

  const AboutLegalRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => AboutLegalPage(
    onBack: () =>
        context.canPop() ? context.pop() : const SettingsRoute().go(context),
    onSessionResetRequested: () => _clearCommerceAndLogin(context),
  );
}
