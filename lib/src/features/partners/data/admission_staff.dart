import '../../../core/session/member_qr_memory.dart';
import '../../profile_settings/data/profile_repository.dart';
import 'store_party_settings.dart';

typedef AdmissionEmployee = ({
  String employeeRef,
  String displayName,
  bool canAdmit,
  int revision,
});

class AdmissionStaffRepository {
  AdmissionStaffRepository({
    required this.storeRef,
    StorePartySettingsCall? call,
  }) : _call = call ?? ProfileRepository().call;

  final String storeRef;
  final StorePartySettingsCall _call;

  Future<({List<AdmissionEmployee> items, String? next})> read({
    String? after,
  }) async {
    final result = await _request({
      'action': 'admissionStaff',
      'after': ?after,
    });
    return (
      items: [
        for (final item in result['items'] as List)
          (
            employeeRef: item['employeeRef'] as String,
            displayName: item['displayName'] as String,
            canAdmit: item['canAdmit'] as bool,
            revision: item['revision'] as int,
          ),
      ],
      next: result['next'] as String?,
    );
  }

  Future<AdmissionEmployee> save(
    AdmissionEmployee employee,
    bool canAdmit,
  ) async {
    final result = await _request({
      'action': 'setAdmission',
      'employeeRef': employee.employeeRef,
      'expectedRevision': employee.revision,
      'canAdmit': canAdmit,
    });
    if (result['employeeRef'] != employee.employeeRef ||
        result['canAdmit'] != canAdmit) {
      throw StateError('核销员设置未确认');
    }
    return (
      employeeRef: employee.employeeRef,
      displayName: employee.displayName,
      canAdmit: canAdmit,
      revision: result['revision'] as int,
    );
  }

  Future<Map<String, dynamic>> _request(Map<String, dynamic> input) async {
    final generation = MemberQrMemory.presentationGeneration;
    final result = await _call('K261005002014', {
      'storeRef': storeRef,
      ...input,
    });
    if (generation != MemberQrMemory.presentationGeneration ||
        result['storeRef'] != storeRef) {
      throw StateError('门店或登录账号已变化');
    }
    return result;
  }
}
