import 'package:flutter/material.dart';

import '../../../core/design_system/king_switch.dart';
import '../../auth/domain/auth_repository.dart';
import '../../club/presentation/reservation_components.dart';
import '../data/admission_staff.dart';
import '../data/store_party_settings.dart';

String admissionStaffTitle(BuildContext context) => reservationText(
  context,
  '活动核销员|Event check-in staff|活動核銷員|พนักงานตรวจบัตรกิจกรรม',
);

class AdmissionStaffPage extends StatefulWidget {
  const AdmissionStaffPage({
    super.key,
    required this.storeRef,
    required this.storeName,
    this.call,
  });

  final String storeRef, storeName;
  final StorePartySettingsCall? call;

  @override
  State<AdmissionStaffPage> createState() => _AdmissionStaffPageState();
}

class _AdmissionStaffPageState extends State<AdmissionStaffPage> {
  late final _repository = AdmissionStaffRepository(
    storeRef: widget.storeRef,
    call: widget.call,
  );
  final _employees = <AdmissionEmployee>[];
  String? _next;
  Object? _failure;
  bool _busy = false;

  String _text(String values) => reservationText(context, values);
  String get _login => _text(
    '权限变更后，请员工退出并重新登录收银端。|After changes, staff must sign out and back in at the register.|權限變更後，請員工登出並重新登入收銀端。|หลังเปลี่ยนสิทธิ์ ให้พนักงานออกจากระบบแคชเชียร์แล้วเข้าสู่ระบบอีกครั้ง',
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? after}) async {
    setState(() {
      _busy = true;
      _failure = null;
      if (after == null) _employees.clear();
    });
    try {
      final page = await _repository.read(after: after);
      _employees.addAll(page.items);
      _next = page.next;
    } catch (error) {
      _failure = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(int index, bool enable) async {
    final employee = _employees[index];
    final effect = _text(
      enable
          ? '该员工将可以核销本店「一起玩」入场券。|This employee will be able to check in Together tickets at this store.|該員工將可以核銷本店「一起玩」入場券。|พนักงานจะตรวจบัตรกิจกรรมของร้านนี้ได้'
          : '该员工将不能再核销本店「一起玩」入场券。|This employee will no longer be able to check in Together tickets at this store.|該員工將不能再核銷本店「一起玩」入場券。|พนักงานจะไม่สามารถตรวจบัตรกิจกรรมของร้านนี้ได้อีก',
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          _text(
            enable
                ? '开通活动核销？|Allow event check-in?|開通活動核銷？|เปิดสิทธิ์ตรวจบัตรหรือไม่'
                : '撤销活动核销？|Revoke event check-in?|撤銷活動核銷？|ยกเลิกสิทธิ์ตรวจบัตรหรือไม่',
          ),
        ),
        content: Text(
          '${widget.storeName}\n${employee.displayName} · ${employee.employeeRef}\n\n$effect\n$_login',
        ),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(_text('取消|Cancel|取消|ยกเลิก')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              _text(
                enable
                    ? '确认开通|Allow|確認開通|ยืนยันการเปิด'
                    : '确认撤销|Revoke|確認撤銷|ยืนยันการยกเลิก',
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      _employees[index] = await _repository.save(employee, enable);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_login)));
      }
    } catch (error) {
      _failure = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => reservationScaffold(
    context,
    title: admissionStaffTitle(context),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        reservationPanel(
          reservationSummaryHeader(
            store: widget.storeName,
            subtitle:
                "${_text('仅列出本店已获收银授权的在职员工。|Only current employees with cashier access are listed.|僅列出本店已獲收銀授權的在職員工。|แสดงเฉพาะพนักงานปัจจุบันของร้านที่มีสิทธิ์ใช้ระบบแคชเชียร์')}\n$_login",
          ),
        ),
        if (_failure != null)
          _error(_failure)
        else ...[
          if (_employees.isEmpty && !_busy)
            Text(
              _text(
                '暂无符合条件的员工|No eligible employees|暫無符合條件的員工|ไม่มีพนักงานที่ตรงเงื่อนไข',
              ),
            ),
          for (var i = 0; i < _employees.length; i++)
            KingSwitchListTile(
              title: Text(_employees[i].displayName),
              subtitle: Text(_employees[i].employeeRef),
              value: _employees[i].canAdmit,
              onChanged: _busy ? null : (value) => _change(i, value),
            ),
          if (_busy)
            Text(_text('正在同步…|Updating…|正在同步…|กำลังซิงค์…'))
          else if (_next != null)
            reservationButton(
              _text('加载更多|Load more|載入更多|โหลดเพิ่มเติม'),
              () => _load(after: _next),
              outline: true,
            ),
        ],
      ],
    ),
  );

  Widget _error(Object? error) {
    final code = error is AuthFailure ? error.code : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text(switch (code) {
            'TOGETHER_OFFICIAL_FORBIDDEN' => '请由店主启用本店官方账号后设置。|The store owner must activate the official store account first.|請由店主啟用本店官方帳號後設定。|เจ้าของร้านต้องเปิดใช้งานบัญชีทางการของร้านก่อน',
            'STORE_PARTY_SETTINGS_CHANGED' => '员工权限已变化，请重新读取。|Permissions changed. Reload to check.|員工權限已變化，請重新讀取。|สิทธิ์พนักงานมีการเปลี่ยนแปลง โปรดโหลดใหม่',
            'CASHIER_EMPLOYEE_UNAVAILABLE' => '该员工已不符合核销条件，请重新读取。|This employee is no longer eligible. Reload to check.|該員工已不符合核銷條件，請重新讀取。|พนักงานไม่ตรงเงื่อนไขแล้ว โปรดโหลดใหม่',
            _ => '未能确认核销权限，请重新读取。|Could not confirm check-in access. Reload to check.|未能確認核銷權限，請重新讀取。|ไม่สามารถยืนยันสิทธิ์ได้ โปรดโหลดใหม่',
          }),
        ),
        const SizedBox(height: 16),
        reservationButton(
          _text('重新读取|Reload|重新讀取|โหลดใหม่'),
          _load,
          outline: true,
        ),
      ],
    );
  }
}
