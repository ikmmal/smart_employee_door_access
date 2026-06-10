import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/theme/vertex_palette.dart';
import '../services/door_pin_service.dart';
import '../services/user_profile_service.dart';
import '../widgets/premium/vertex_backdrop.dart';

class EmployeeListScreen extends StatefulWidget {
  const EmployeeListScreen({super.key});

  @override
  State<EmployeeListScreen> createState() => _EmployeeListScreenState();
}

class _EmployeeListScreenState extends State<EmployeeListScreen> {
  final _profileService = UserProfileService();
  bool _isLoading = true;
  bool _canEditEmployees = false;
  List<Map<String, String>> _employees = [];
  Map<String, String> _doorPins = Map<String, String>.from(
    DoorPinService.defaultPinsByRoleKey,
  );

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);
    try {
      final context = await _resolveViewerContext();
      final snapshot = await FirebaseFirestore.instance.collection('users').get();
      final employees = snapshot.docs
          .map((doc) {
            final profile = _profileService.buildProfileData(
              doc.data(),
              sourceDocumentId: doc.id,
            );
            return {
              'docId': doc.id,
              'id': _profileService.readString(profile['employeeId']) ?? doc.id,
              'name':
                  _profileService.readString(profile['name']) ??
                  'Unknown Employee',
              'role': _profileService.readString(profile['role']) ?? 'Employee',
              'email': _profileService.readString(profile['email']) ?? '-',
              'phone': _profileService.readString(profile['phone']) ?? '-',
              'department': _profileService.readString(profile['department']) ?? '-',
              'gender': _profileService.readString(profile['gender']) ?? '-',
              'company': _profileService.readString(profile['company']) ?? '-',
              'joined': _profileService.readString(profile['joined']) ?? '-',
              'status': _profileService.readString(profile['status']) ?? '-',
            };
          })
          .where((employee) => _shouldIncludeEmployee(employee, context))
          .toList()
        ..sort((a, b) => (a['name'] ?? '').compareTo(b['name'] ?? ''));

      final doorPins = await DoorPinService.instance.loadPins();

      if (!mounted) return;
      setState(() {
        _employees = employees;
        _canEditEmployees = context.canEditEmployees;
        _doorPins = doorPins;
      });
    } catch (_) {
      if (!mounted) return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<_EmployeeListViewerContext> _resolveViewerContext() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const _EmployeeListViewerContext(
        canEditEmployees: false,
        isHrViewer: false,
      );
    }
    final profileData = await _profileService.resolveUserProfileData(currentUser);
    final canonical = _profileService.buildProfileData(
      profileData,
      authUser: currentUser,
      fallbackEmail: currentUser.email,
    );
    final isHrViewer = _isHrRole(canonical['role']);
    return _EmployeeListViewerContext(
      canEditEmployees: isHrViewer,
      isHrViewer: isHrViewer,
      viewerUid: currentUser.uid,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadEmployees,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
                children: [
                  const Text('Employee List', style: VertexPalette.h1),
                  const SizedBox(height: 6),
                  const Text('Staff profile overview', style: VertexPalette.subtle),
                  const SizedBox(height: 16),
                  if (_isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.only(top: 30),
                        child: CircularProgressIndicator(color: VertexPalette.primaryBlue),
                      ),
                    )
                  else if (_employees.isEmpty)
                    _emptyCard('No employees found.')
                  else
                    ..._employees.map(_employeeCard),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _employeeCard(Map<String, String> employee) {
    final doorPinRow =
        _canEditEmployees ? _doorPinRow(employee) : null;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: VertexPalette.glassCard(radius: 16, glowAlpha: 0.1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(employee['name'] ?? '-', style: VertexPalette.title),
          const SizedBox(height: 4),
          Text(employee['role'] ?? '-', style: VertexPalette.subtle),
          const SizedBox(height: 8),
          Text(employee['email'] ?? '-', style: VertexPalette.body),
          const SizedBox(height: 4),
          Text('Phone: ${employee['phone']}', style: VertexPalette.subtle),
          const SizedBox(height: 4),
          Text('Gender: ${employee['gender']}', style: VertexPalette.subtle),
          const SizedBox(height: 4),
          Text('Joined: ${employee['joined']}', style: VertexPalette.subtle),
          const SizedBox(height: 2),
          Text('Status: ${employee['status']}', style: VertexPalette.subtle),
          const SizedBox(height: 6),
          Text('ID: ${employee['id'] ?? '-'}', style: VertexPalette.subtle),
          if (doorPinRow != null) ...[
            const SizedBox(height: 8),
            doorPinRow,
          ],
          if (_canEditEmployees) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () => _openEditEmployeeDialog(employee),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: VertexPalette.brandGradient,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                    boxShadow: [
                      BoxShadow(
                        color: VertexPalette.primaryBlue.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget? _doorPinRow(Map<String, String> employee) {
    if (!DoorPinService.instance.showsPinForRole(employee['role'])) {
      return null;
    }
    final roleKey = DoorPinService.instance.roleKeyForRoleLabel(employee['role']);
    final pin = _doorPins[roleKey] ??
        DoorPinService.defaultPinsByRoleKey[roleKey] ??
        '----';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: VertexPalette.primaryBlue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: VertexPalette.primaryBlue.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 16,
            color: VertexPalette.primaryBlue,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Door access PIN: $pin',
              style: VertexPalette.body.copyWith(
                color: VertexPalette.primaryBlue,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: VertexPalette.glassCard(radius: 16),
      child: Text(message, style: VertexPalette.subtle),
    );
  }

  bool _isProductionManagerRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');
    return compact == 'productionmanager' ||
        compact == 'manager' ||
        compact == 'admin' ||
        compact == 'administrator' ||
        compact == 'productionlead';
  }

  bool _isHrRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');
    return compact == 'hr' ||
        compact == 'humanresources' ||
        compact == 'humanresource' ||
        compact == 'peopleops';
  }

  bool _shouldIncludeEmployee(
    Map<String, String> employee,
    _EmployeeListViewerContext context,
  ) {
    if (!context.isHrViewer) {
      return !_isProductionManagerRole(employee['role']);
    }

    final role = employee['role'];
    final docId = employee['docId'];

    // HR should manage Production Manager + Employee only, not HR entries.
    if (_isHrRole(role)) return false;
    if (docId != null && docId == context.viewerUid) return false;
    return true;
  }

  String _normalizeRoleForDropdown(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');

    if (compact == 'productionmanager' ||
        compact == 'manager' ||
        compact == 'admin' ||
        compact == 'administrator' ||
        compact == 'productionlead') {
      return 'Production Manager';
    }
    if (compact == 'hr' ||
        compact == 'humanresources' ||
        compact == 'humanresource' ||
        compact == 'peopleops') {
      return 'HR';
    }
    return 'Employee';
  }

  String _normalizeStatusForDropdown(String? status) {
    final normalized = (status ?? '').trim().toLowerCase();
    if (normalized == 'inactive' || normalized == 'disabled') {
      return 'Inactive';
    }
    return 'Active';
  }

  Future<void> _openEditEmployeeDialog(Map<String, String> employee) async {
    final docId = employee['docId'];
    if (docId == null || docId.isEmpty) return;

    final nameCtrl = TextEditingController(text: employee['name']);
    final emailCtrl = TextEditingController(text: employee['email']);
    final phoneCtrl = TextEditingController(text: employee['phone']);
    final idCtrl = TextEditingController(text: employee['id']);
    final genderCtrl = TextEditingController(text: employee['gender']);
    final joinedCtrl = TextEditingController(text: employee['joined']);
    String roleValue = _normalizeRoleForDropdown(employee['role']);
    String statusValue = _normalizeStatusForDropdown(employee['status']);
    String roleKey = DoorPinService.instance.roleKeyForRoleLabel(roleValue);
    final pinCtrl = TextEditingController(
      text: _doorPins[roleKey] ?? DoorPinService.defaultPinsByRoleKey[roleKey] ?? '',
    );
    final pinFormKey = GlobalKey<FormState>();

    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.82,
            ),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
            decoration: VertexPalette.glassCard(radius: 26, glowAlpha: 0.14),
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                final showDoorPin =
                    DoorPinService.instance.showsPinForRole(roleValue);

                return Column(
                  children: [
                    Row(
                      children: const [
                        Icon(
                          Icons.edit_rounded,
                          color: VertexPalette.primaryBlue,
                          size: 20,
                        ),
                        SizedBox(width: 8),
                        Text('Edit Employee', style: VertexPalette.title),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Form(
                          key: pinFormKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _dialogField(nameCtrl, 'Name'),
                              _dialogField(emailCtrl, 'Email'),
                              _dialogField(phoneCtrl, 'Phone'),
                              _dialogField(idCtrl, 'Employee ID'),
                              _dialogField(genderCtrl, 'Gender'),
                              _dialogField(joinedCtrl, 'Joined'),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String>(
                                initialValue: roleValue,
                                dropdownColor: VertexPalette.cardBase,
                                iconEnabledColor: VertexPalette.textPrimary,
                                style: const TextStyle(
                                  color: VertexPalette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: _dialogDecoration('Role'),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'Production Manager',
                                    child: Text('Production Manager'),
                                  ),
                                  DropdownMenuItem(value: 'HR', child: Text('HR')),
                                  DropdownMenuItem(
                                    value: 'Employee',
                                    child: Text('Employee'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setDialogState(() {
                                    roleValue = value;
                                    roleKey = DoorPinService.instance
                                        .roleKeyForRoleLabel(roleValue);
                                    if (DoorPinService.instance
                                        .showsPinForRole(roleValue)) {
                                      pinCtrl.text = _doorPins[roleKey] ??
                                          DoorPinService
                                              .defaultPinsByRoleKey[roleKey] ??
                                          '';
                                    }
                                  });
                                },
                              ),
                              if (showDoorPin) ...[
                                const SizedBox(height: 10),
                                TextFormField(
                                  controller: pinCtrl,
                                  keyboardType: TextInputType.number,
                                  maxLength: 4,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: const TextStyle(
                                    color: VertexPalette.textPrimary,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 4,
                                    fontSize: 18,
                                  ),
                                  decoration: _dialogDecoration(
                                    'Door access PIN (4 digits)',
                                  ),
                                  validator: (value) {
                                    final v = (value ?? '').trim();
                                    if (!RegExp(r'^\d{4}$').hasMatch(v)) {
                                      return 'Enter exactly 4 digits';
                                    }
                                    return null;
                                  },
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    roleKey == 'production_manager'
                                        ? 'Shared by all Production Managers for door access.'
                                        : 'Shared by all Employees for door access.',
                                    style: VertexPalette.subtle.copyWith(
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                initialValue: statusValue,
                                dropdownColor: VertexPalette.cardBase,
                                iconEnabledColor: VertexPalette.textPrimary,
                                style: const TextStyle(
                                  color: VertexPalette.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: _dialogDecoration('Status'),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'Active',
                                    child: Text('Active'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Inactive',
                                    child: Text('Inactive'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) statusValue = value;
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        style: TextButton.styleFrom(
                          foregroundColor: VertexPalette.textSecondary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: VertexPalette.brandGradient,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: VertexPalette.primaryBlue.withValues(alpha: 0.35),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            if (pinFormKey.currentState?.validate() ?? true) {
                              Navigator.pop(context, true);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Save',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );

    if (shouldSave != true) {
      return;
    }

    try {
      if (DoorPinService.instance.showsPinForRole(roleValue)) {
        await DoorPinService.instance.updatePinForRoleKey(
          DoorPinService.instance.roleKeyForRoleLabel(roleValue),
          pinCtrl.text.trim(),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: VertexPalette.danger,
          ),
        );
      }
      return;
    }

    await FirebaseFirestore.instance.collection('users').doc(docId).set({
      'name': nameCtrl.text.trim(),
      'email': emailCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'employeeId': idCtrl.text.trim(),
      'gender': genderCtrl.text.trim(),
      'joined': joinedCtrl.text.trim(),
      'role': roleValue,
      'status': statusValue,
    }, SetOptions(merge: true));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Employee profile and door PIN saved.'),
        backgroundColor: VertexPalette.success,
      ),
    );
    await _loadEmployees();
  }

  Widget _dialogField(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        style: const TextStyle(
          color: VertexPalette.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        decoration: _dialogDecoration(label),
      ),
    );
  }

  InputDecoration _dialogDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: VertexPalette.textFaint),
      filled: true,
      fillColor: VertexPalette.deepNavy.withValues(alpha: 0.78),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: VertexPalette.primaryBlue, width: 1.2),
      ),
    );
  }
}

class _EmployeeListViewerContext {
  const _EmployeeListViewerContext({
    required this.canEditEmployees,
    required this.isHrViewer,
    this.viewerUid,
  });

  final bool canEditEmployees;
  final bool isHrViewer;
  final String? viewerUid;
}

