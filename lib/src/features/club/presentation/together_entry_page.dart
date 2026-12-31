import '../data/together_party_draft.dart';
import '../../../core/design_system/king_language.dart';
import 'together_artwork_upload_page.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/session/secure_session_store.dart';
import '../../auth/data/auth_repository_provider.dart';
import '../../home/data/home_city_catalog.dart';
import '../../home/presentation/home_city_page.dart';
import '../data/secure_together_play_repository.dart';
import '../data/secure_together_publication.dart';
import '../data/secure_together_store_repository.dart';
import '../data/together_play.dart';
import 'legacy_club_components.dart';
import 'together_booking_page.dart';
import 'together_party_create_page.dart';
import 'together_today_page.dart';
import 'together_ticket_page.dart';

class TogetherEntryPage extends StatefulWidget {
  const TogetherEntryPage({
    super.key,
    required this.onBack,
    this.initialCity,
    this.repository,
    this.restoreCity,
    this.personalCreation = false,
  });
  final VoidCallback onBack;
  final bool personalCreation;
  final HomeCity? initialCity;
  final SecureTogetherPlayRepository? repository;
  final Future<HomeCity?> Function()? restoreCity;
  @override
  State<TogetherEntryPage> createState() => _TogetherEntryPageState();
}

class _TogetherEntryPageState extends State<TogetherEntryPage> {
  late final repository =
      widget.repository ??
      SecureTogetherPlayRepository.secure(kingclubApiBaseUrl);
  late final personalStores = SecureTogetherStoreRepository.secure(
    kingclubApiBaseUrl,
  );
  late final personalPublication = SecureTogetherPublication.secure(
    kingclubApiBaseUrl,
  );
  HomeCity? city;
  bool loading = true;
  String? error;
  int revision = 0;
  StreamSubscription<void>? sessionChanges;

  @override
  void initState() {
    super.initState();
    city =
        HomeCitySession.manualCity.value ??
        widget.initialCity ??
        HomeCitySession.current;
    loading = city == null;
    sessionChanges = SecureSessionStore.changes.stream.listen((_) {
      if (mounted) setState(() => revision++);
    });
    if (city == null) unawaited(_restoreCity());
  }

  Future<void> _restoreCity() async {
    try {
      if (widget.restoreCity != null) {
        final restored = await widget.restoreCity!();
        if (mounted) {
          setState(() {
            city = restored;
            loading = false;
          });
        }
        return;
      }
      final catalog = await HomeCityCatalog.load();
      final history = await const HomeCityHistory().read();
      if (!mounted) return;
      setState(() {
        city = history.isEmpty ? null : catalog.byCode[history.first];
        loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = '城市列表暂不可用';
        });
      }
    }
  }

  Future<void> _chooseCity() async {
    try {
      final catalog = await HomeCityCatalog.load();
      if (!mounted) return;
      final selected = await Navigator.of(context).push<HomeCity>(
        MaterialPageRoute(
          builder: (_) => HomeCityPage(catalog: catalog, current: city),
        ),
      );
      if (mounted && selected != null) {
        HomeCitySession.select(selected);
        setState(() {
          city = selected;
          error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => error = '城市列表暂不可用，请重试');
    }
  }

  Future<void> _admission(TogetherParty party) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => TogetherTicketPage(
            party: party,
            removalRepository: repository,
            reload: repository.admission,
          ),
        ),
      );

  Future<bool> _createPersonal() async {
    final published = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (route) => TogetherEntryPage(
          initialCity: city,
          personalCreation: true,
          onBack: () => Navigator.of(route).pop(),
        ),
      ),
    );
    if (!mounted) return false;
    final selected = HomeCitySession.manualCity.value;
    if (selected != null && selected.code != city?.code) {
      setState(() => city = selected);
      return false;
    }
    return published != null;
  }

  @override
  void dispose() {
    sessionChanges?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = city;
    if (selected == null) {
      return LegacyClubScaffold(
        title: kingText(
          Localizations.localeOf(context),
          widget.personalCreation
              ? ['创建派对', 'Create a party', '建立派對', 'สร้างปาร์ตี้']
              : ['AA邀请', 'AA invitations', 'AA邀請', 'คำเชิญแบบ AA'],
        ),
        titleColor: Colors.white,
        titleFontSize: 17,
        titleFontWeight: FontWeight.w600,
        headerHeight: 56,
        onBack: widget.onBack,
        showMockLabel: false,
        child: Center(
          child: loading
              ? const CircularProgressIndicator(color: legacyGold)
              : TextButton(
                  onPressed: _chooseCity,
                  child: Text(
                    error ??
                        (widget.personalCreation ? '选择城市，预订卡座' : '选择城市，查看同城组局'),
                  ),
                ),
        ),
      );
    }
    if (widget.personalCreation) {
      return TogetherPartyCreatePage(
        key: const ValueKey('personal-together-create'),
        personal: true,
        onSelectCity: _chooseCity,
        cityCode: selected.code,
        cityName: selected.name,
        onBack: widget.onBack,
        stores: personalStores,
        publication: personalPublication,
        uploadArtwork: () async {
          return Navigator.of(context).push<TogetherArtwork>(
            MaterialPageRoute<TogetherArtwork>(
              builder: (_) =>
                  TogetherArtworkUploadPage(repository: personalPublication),
            ),
          );
        },
      );
    }
    return TogetherTodayPage(
      key: ValueKey('today:$revision'),
      repository: repository,
      cityCode: selected.code,
      cityName: selected.name,
      onHome: widget.onBack,
      onCreatePersonal: _createPersonal,
      onSelectCity: _chooseCity,
      stores: personalStores,
      onAdmission: _admission,
      onJoin: (party) async {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                TogetherBookingPage(party: party, repository: repository),
          ),
        );
      },
    );
  }
}
