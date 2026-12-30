import '../../../core/session/member_qr_memory.dart';
import '../../profile_settings/data/profile_repository.dart';

typedef StorePartySettings = ({bool enabled, int revision});

typedef StorePartySettingsCall = Future<Map<String, dynamic>> Function(
  String id,
  Map<String, dynamic> input,
);

class StorePartySettingsRepository {
  StorePartySettingsRepository({
    required this.storeRef,
    StorePartySettingsCall? call,
  }) : _call = call ?? ProfileRepository().call;

  final String storeRef;
  final StorePartySettingsCall _call;

  Future<StorePartySettings> read() => _request({'action': 'read'});

  Future<StorePartySettings> save(bool enabled, int revision) => _request({
    'action': 'save',
    'personalPartyEnabled': enabled,
    'expectedRevision': revision,
  });

  Future<StorePartySettings> _request(Map<String, dynamic> input) async {
    final generation = MemberQrMemory.presentationGeneration;
    final result = await _call('K261005002014', {
      'storeRef': storeRef,
      ...input,
    });
    if (generation != MemberQrMemory.presentationGeneration ||
        result['storeRef'] != storeRef) {
      throw StateError('门店或登录账号已变化');
    }
    return (
      enabled: result['personalPartyEnabled'] as bool,
      revision: result['revision'] as int,
    );
  }
}
