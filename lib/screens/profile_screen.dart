import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/vertex_palette.dart';
import '../services/door_pin_service.dart';
import '../services/firebase_auth_service.dart';
import '../services/user_profile_service.dart';
import '../widgets/premium/vertex_backdrop.dart';
import 'login_screen.dart';

/// -----------------------------------------------------------------------------
/// VERTEX — Profile (Employee Credential Card)
///
/// All Firestore / FirebaseAuth logic is unchanged. Only UI/UX has been
/// upgraded to a premium dark neon style with a subtle Vertex logo watermark
/// on the employee ID card.
/// -----------------------------------------------------------------------------
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _kAvatarKeys = [
    'avatar1',
    'avatar2',
    'avatar3',
    'avatar4',
    'avatar5',
    'avatar6',
    'avatar7',
    'avatar8',
  ];

  Map<String, dynamic>? userData;
  bool isLoading = true;
  bool _isSavingAvatar = false;
  String? _doorAccessPin;
  final _userProfileService = UserProfileService();

  late final AnimationController _glow;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
    loadUserProfile();
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  Future<void> loadUserProfile() async {
    if (mounted) setState(() => isLoading = true);

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (!mounted) return;
        setState(() {
          userData = _defaultUserData();
          isLoading = false;
        });
        return;
      }

      final profileData = await _userProfileService.resolveUserProfileData(
        currentUser,
      );

      if (!mounted) return;

      Map<String, dynamic>? nextUserData;
      if (profileData != null && profileData.isNotEmpty) {
        nextUserData = _userProfileService.buildProfileData(
          profileData,
          authUser: currentUser,
          fallbackEmail: currentUser.email,
        );
      } else {
        nextUserData = _defaultUserData(fallbackEmail: currentUser.email);
      }

      String? doorPin;
      if (_isHrRole(_readString(nextUserData['role']))) {
        doorPin = await DoorPinService.instance.pinForRole(
          _readString(nextUserData['role']),
        );
      }

      if (!mounted) return;
      setState(() {
        userData = nextUserData;
        _doorAccessPin = doorPin;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading profile: $e');
      if (!mounted) return;
      setState(() {
        userData = _defaultUserData(
          fallbackEmail: FirebaseAuth.instance.currentUser?.email,
        );
        isLoading = false;
      });
    }
  }

  String? _selectedAvatarKey() {
    final value = _readString(userData?['selectedAvatar']);
    if (value != null && _kAvatarKeys.contains(value)) {
      return value;
    }
    return null;
  }

  String _avatarAssetPath(String avatarKey) => 'assets/avatars/$avatarKey.png';

  void _showPremiumSnackBar(String message, {bool isError = false}) {
    final color = isError ? VertexPalette.danger : VertexPalette.primaryBlue;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          backgroundColor: VertexPalette.cardBase,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: color.withValues(alpha: 0.35)),
          ),
        ),
      );
  }

  Future<void> _openAvatarPicker() async {
    if (_isSavingAvatar) return;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _AvatarPickerSheet(
              selectedAvatar: _selectedAvatarKey(),
              avatarKeys: _kAvatarKeys,
              assetPathBuilder: _avatarAssetPath,
              onSelected: (avatarKey) => _saveSelectedAvatar(avatarKey),
            ),
          ),
        );
      },
    );
  }

  Future<void> _saveSelectedAvatar(String avatarKey) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || _isSavingAvatar) return;

    final previousUserData =
        userData == null ? null : Map<String, dynamic>.from(userData!);

    if (_selectedAvatarKey() == avatarKey) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    Navigator.of(context).pop();

    setState(() {
      _isSavingAvatar = true;
      userData = {
        ...?previousUserData,
        'selectedAvatar': avatarKey,
      };
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .set({'selectedAvatar': avatarKey}, SetOptions(merge: true));

      if (!mounted) return;
      setState(() => _isSavingAvatar = false);
      _showPremiumSnackBar('Profile avatar updated.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSavingAvatar = false;
        userData = previousUserData;
      });
      _showPremiumSnackBar(
        'Unable to update avatar right now.',
        isError: true,
      );
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        backgroundColor: VertexPalette.darkNavy,
        body: Stack(
          children: [
            VertexBackdrop(),
            SafeArea(
              child: Center(
                child: CircularProgressIndicator(
                  color: VertexPalette.primaryBlue,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: VertexPalette.darkNavy,
      body: Stack(
        children: [
          const VertexBackdrop(),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: loadUserProfile,
              color: VertexPalette.primaryBlue,
              backgroundColor: VertexPalette.cardBase,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                child: Column(
                  children: [
                    _buildHeader(context),
                    _buildEmployeeCard(),
                    _buildInfoSection(),
                    _buildSettingsSection(context),
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Header ----------------
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: VertexPalette.secondaryViolet,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: VertexPalette.secondaryViolet.withValues(
                              alpha: 0.7,
                            ),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'IDENTITY',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: VertexPalette.secondaryViolet,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Profile', style: VertexPalette.h1),
                const SizedBox(height: 4),
                const Text(
                  'Your credential & settings',
                  style: VertexPalette.subtle,
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: VertexPalette.glassGradient,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
              boxShadow: [
                BoxShadow(
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: IconButton(
              onPressed: _openSelfProfileEditor,
              icon: const Icon(
                Icons.settings_outlined,
                color: VertexPalette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Employee Card (with Vertex watermark) ----------------
  Widget _buildEmployeeCard() {
    final displayName = _displayValue('name', 'Unknown User');
    final role = _displayValue('role', 'No Role');
    final employeeId = _displayValue('employeeId', 'N/A');
    final company = _displayValue('company', 'Vertex Industrial');
    const isActive = true;

    final radius = BorderRadius.circular(28);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: AnimatedBuilder(
        animation: _glow,
        builder: (context, _) {
          final t = _glow.value;
          return Container(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: VertexPalette.primaryBlue.withValues(
                    alpha: 0.35 + t * 0.08,
                  ),
                  blurRadius: 40,
                  spreadRadius: 2,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: VertexPalette.accentMagenta.withValues(alpha: 0.28),
                  blurRadius: 50,
                  offset: const Offset(0, 30),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  // Base dark gradient surface
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF10194A),
                          Color(0xFF0A1030),
                          Color(0xFF1A0E36),
                        ],
                      ),
                    ),
                  ),

                  // Animated neon light wash
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0.55,
                      child: Transform.rotate(
                        angle: t * 6.28318,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              center: const Alignment(-0.6, -0.8),
                              radius: 1.2,
                              colors: [
                                VertexPalette.primaryBlue.withValues(
                                  alpha: 0.25,
                                ),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -40,
                    right: -40,
                    child: Container(
                      width: 220,
                      height: 220,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            VertexPalette.accentMagenta.withValues(
                              alpha: 0.26,
                            ),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Full-card VERTEX watermark using the supplied brand mark.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Opacity(
                        opacity: 0.16,
                        child: ClipRect(
                          child: Transform.scale(
                            scale: 1.14,
                            child: Image.asset(
                              'assets/images/vertex_symbol_mark.png',
                              fit: BoxFit.cover,
                              alignment: Alignment.center,
                              filterQuality: FilterQuality.high,
                              errorBuilder: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Neon border overlay (gradient glow stroke)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Content
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                color: Colors.white.withValues(alpha: 0.10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.badge_rounded,
                                    color: Colors.white70,
                                    size: 14,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'EMPLOYEE CREDENTIAL',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: LinearGradient(
                                  colors: [
                                    VertexPalette.primaryBlue.withValues(
                                      alpha: 0.35,
                                    ),
                                    VertexPalette.secondaryViolet.withValues(
                                      alpha: 0.30,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.25),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: VertexPalette.primaryBlue
                                        .withValues(alpha: 0.45),
                                    blurRadius: 14,
                                    offset: const Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.nfc_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _buildGlowingAvatar(),
                        const SizedBox(height: 10),
                        Text(
                          _isSavingAvatar
                              ? 'Updating avatar...'
                              : 'Tap avatar to edit profile image',
                          style: VertexPalette.subtle.copyWith(
                            color: VertexPalette.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          displayName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                            height: 1.1,
                            shadows: [
                              Shadow(
                                color: Color(0x8018C8FF),
                                blurRadius: 18,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: Colors.white.withValues(alpha: 0.08),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Text(
                            role.toUpperCase(),
                            style: const TextStyle(
                              color: Color(0xFFD8DEF5),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.3,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        _activeGlowBadge(isActive),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            color: Colors.white.withValues(alpha: 0.06),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Expanded(child: _cardStat(employeeId, 'ID')),
                              Container(
                                width: 1,
                                height: 40,
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                              Expanded(child: _cardStat(company, 'Company')),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _activeGlowBadge(bool isActive) {
    final color = isActive ? VertexPalette.success : VertexPalette.danger;
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, _) {
        final t = _glow.value;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: color.withValues(alpha: 0.16),
            border: Border.all(color: color.withValues(alpha: 0.6)),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.30 + t * 0.20),
                blurRadius: 18 + t * 8,
                spreadRadius: 1,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.9),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isActive ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.4,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGlowingAvatar() {
    final selectedAvatar = _selectedAvatarKey();

    return AnimatedBuilder(
      animation: _glow,
      builder: (context, _) {
        final t = _glow.value;
        return GestureDetector(
          onTap: _isSavingAvatar ? null : _openAvatarPicker,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: SweepGradient(
                    startAngle: 0,
                    endAngle: 6.28318,
                    transform: GradientRotation(t * 6.28318),
                    colors: [
                      VertexPalette.primaryBlue,
                      VertexPalette.secondaryViolet,
                      VertexPalette.accentMagenta,
                      VertexPalette.primaryBlue,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: VertexPalette.primaryBlue.withValues(
                        alpha: 0.45 + t * 0.20,
                      ),
                      blurRadius: 28 + t * 10,
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: VertexPalette.accentMagenta.withValues(alpha: 0.35),
                      blurRadius: 36,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: VertexPalette.deepNavy,
                  ),
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          VertexPalette.primaryBlue.withValues(alpha: 0.25),
                          VertexPalette.secondaryViolet.withValues(alpha: 0.18),
                        ],
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: ClipOval(
                      child: selectedAvatar == null
                          ? const Icon(
                              Icons.person_rounded,
                              size: 48,
                              color: Colors.white,
                            )
                          : Transform.scale(
                              scale: avatarDisplayScale(selectedAvatar),
                              child: Image.asset(
                                _avatarAssetPath(selectedAvatar),
                                fit: BoxFit.cover,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -2,
                bottom: -2,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: _isSavingAvatar
                        ? null
                        : VertexPalette.brandGradient,
                    color: _isSavingAvatar ? VertexPalette.cardBase : null,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: VertexPalette.primaryBlue.withValues(alpha: 0.35),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: _isSavingAvatar
                      ? const Padding(
                          padding: EdgeInsets.all(7),
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.edit_rounded,
                          size: 15,
                          color: Colors.white,
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _cardStat(String value, String label) {
    final formattedValue = _formatDisplayValue(value);
    final valueFontSize = _valueFontSize(value, baseSize: 14, minSize: 11.5);

    return Column(
      children: [
        Text(
          formattedValue,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: valueFontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.2,
          ),
          overflow: TextOverflow.ellipsis,
          maxLines: 2,
        ),
        const SizedBox(height: 4),
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: Color(0xFFB6BED6),
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }

  // ---------------- Info Section ----------------
  Widget _buildInfoSection() {
    final role = _readString(userData?['role']);
    final canEditPersonalInfo =
        _isProductionManagerRole(role) || _isHrRole(role);
    final email = _displayValue(
      'email',
      FirebaseAuth.instance.currentUser?.email ?? 'No Email',
    );
    final phone = _displayValue('phone', 'No Phone');
    final gender = _displayValue('gender', 'No Gender');
    final department = _displayValue('department', 'No Department');
    final joined = _displayValue('joined', 'No Join Date');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          title: 'Personal Information',
          subtitle: 'Synced from your profile',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: VertexPalette.glassCard(radius: 22, glowAlpha: 0.10),
                child: Column(
                  children: [
                    _infoTile(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: email,
                    ),
                    _divider(),
                    _infoTile(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: phone,
                    ),
                    _divider(),
                    _infoTile(
                      icon: _genderIcon(gender),
                      label: 'Gender',
                      value: gender,
                    ),
                    _divider(),
                    _infoTile(
                      icon: Icons.business_outlined,
                      label: 'Department',
                      value: department,
                    ),
                    _divider(),
                    _infoTile(
                      icon: Icons.calendar_today_outlined,
                      label: 'Joined',
                      value: joined,
                    ),
                    if (_isHrRole(role)) ...[
                      _divider(),
                      _infoTile(
                        icon: Icons.lock_outline_rounded,
                        label: 'Door access PIN',
                        value: _doorAccessPin ?? '----',
                      ),
                    ],
                  ],
                ),
              ),
              if (canEditPersonalInfo)
                Positioned(
                  right: 10,
                  top: 10,
                  child: GestureDetector(
                    onTap: _openSelfProfileEditor,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: VertexPalette.brandGradient,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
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
                        size: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------- Settings ----------------
  Widget _buildSettingsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          title: 'Preferences',
          subtitle: 'Manage notifications, security and more',
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            decoration: VertexPalette.glassCard(radius: 22, glowAlpha: 0.10),
            child: Column(
              children: [
                _infoTile(
                  icon: Icons.notifications_outlined,
                  label: 'Notifications',
                  value: 'Manage alerts',
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: VertexPalette.textFaint,
                  ),
                  onTap: () {},
                ),
                _divider(),
                _infoTile(
                  icon: Icons.security_outlined,
                  label: 'Security',
                  value: 'Biometric & password',
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: VertexPalette.textFaint,
                  ),
                  onTap: () {},
                ),
                _divider(),
                _infoTile(
                  icon: Icons.help_outline_rounded,
                  label: 'Help & Support',
                  value: 'Get assistance',
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: VertexPalette.textFaint,
                  ),
                  onTap: () {},
                ),
                _divider(),
                _infoTile(
                  icon: Icons.logout_rounded,
                  label: 'Sign Out',
                  value: 'Logout from account',
                  destructive: true,
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: VertexPalette.textFaint,
                  ),
                  onTap: () => _handleLogout(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- Shared helpers ----------------
  Widget _sectionHeader({
    required String title,
    required String subtitle,
    String? actionLabel,
    VoidCallback? onActionTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 22,
            decoration: BoxDecoration(
              gradient: VertexPalette.brandGradient,
              borderRadius: BorderRadius.circular(4),
              boxShadow: [
                BoxShadow(
                  color: VertexPalette.primaryBlue.withValues(alpha: 0.55),
                  blurRadius: 10,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: VertexPalette.title),
                const SizedBox(height: 2),
                Text(subtitle, style: VertexPalette.subtle),
              ],
            ),
          ),
          if (actionLabel != null && onActionTap != null)
            TextButton.icon(
              onPressed: onActionTap,
              style: TextButton.styleFrom(
                foregroundColor: VertexPalette.primaryBlue,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const Icon(Icons.edit_rounded, size: 14),
              label: Text(actionLabel),
            ),
        ],
      ),
    );
  }

  Widget _infoTile({
    required IconData icon,
    required String label,
    required String value,
    Widget? trailing,
    VoidCallback? onTap,
    bool destructive = false,
  }) {
    final accent = destructive
        ? VertexPalette.danger
        : VertexPalette.primaryBlue;
    final formattedValue = _formatDisplayValue(value);
    final valueFontSize = _valueFontSize(value);

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.24),
                  accent.withValues(alpha: 0.08),
                ],
              ),
              border: Border.all(color: accent.withValues(alpha: 0.40)),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Icon(icon, color: accent, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: VertexPalette.textFaint,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  formattedValue,
                  style: TextStyle(
                    fontSize: valueFontSize,
                    fontWeight: FontWeight.w700,
                    color: destructive
                        ? VertexPalette.danger
                        : VertexPalette.textPrimary,
                    height: 1.28,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing],
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: content,
      ),
    );
  }

  Widget _divider() {
    return Divider(
      height: 1,
      thickness: 1,
      color: Colors.white.withValues(alpha: 0.06),
    );
  }

  String _formatDisplayValue(String value) {
    return value.replaceAllMapped(
      RegExp(r'([@._\-\/])'),
      (match) => '${match.group(0)}\u200B',
    );
  }

  double _valueFontSize(
    String value, {
    double baseSize = 14.5,
    double minSize = 12.5,
  }) {
    final length = value.trim().length;
    if (length >= 36) return minSize;
    if (length >= 24) return baseSize - 1;
    return baseSize;
  }

  IconData _genderIcon(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'male' || normalized == 'lelaki') {
      return Icons.male_rounded;
    }
    if (normalized == 'female' || normalized == 'perempuan') {
      return Icons.female_rounded;
    }
    return Icons.transgender_rounded;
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
        compact == 'hcm' ||
        compact == 'humanresources' ||
        compact == 'humanresource' ||
        compact == 'humancapitalmanagement' ||
        compact.contains('humanresource') ||
        compact.contains('humancapital') ||
        compact == 'peopleops';
  }

  Future<void> _openSelfProfileEditor() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null || userData == null) return;

    final role = _readString(userData?['role']);
    if (!_isProductionManagerRole(role) && !_isHrRole(role)) {
      _showPremiumSnackBar(
        'Only Production Manager or HR can edit profile here.',
        isError: true,
      );
      return;
    }

    final nameCtrl = TextEditingController(text: _displayValue('name', ''));
    final phoneCtrl = TextEditingController(text: _displayValue('phone', ''));
    final genderCtrl = TextEditingController(text: _displayValue('gender', ''));
    final joinedCtrl = TextEditingController(text: _displayValue('joined', ''));
    final isHr = _isHrRole(role);
    final pinCtrl = TextEditingController(
      text: _doorAccessPin ??
          DoorPinService.defaultPinsByRoleKey['hr'] ??
          '',
    );
    final formKey = GlobalKey<FormState>();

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
            child: Column(
              children: [
                Row(
                  children: const [
                    Icon(
                      Icons.edit_rounded,
                      color: VertexPalette.primaryBlue,
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text('Edit My Profile', style: VertexPalette.title),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Form(
                      key: formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _editField(nameCtrl, 'Name'),
                          _editField(phoneCtrl, 'Phone'),
                          _editField(genderCtrl, 'Gender'),
                          _editField(joinedCtrl, 'Joined'),
                          if (isHr) ...[
                            const SizedBox(height: 4),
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
                              decoration: _editFieldDecoration(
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
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Used when you open any door. Shared by all HR staff.',
                                style: VertexPalette.subtle.copyWith(fontSize: 11.5),
                              ),
                            ),
                          ],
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
                            if (formKey.currentState?.validate() ?? true) {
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
            ),
          ),
        );
      },
    );

    if (shouldSave != true) return;

    if (isHr) {
      try {
        await DoorPinService.instance.updateSelfServicePin(
          role,
          pinCtrl.text.trim(),
        );
      } catch (e) {
        if (mounted) {
          _showPremiumSnackBar(
            e.toString().replaceFirst('Exception: ', ''),
            isError: true,
          );
        }
        return;
      }
    }

    await FirebaseFirestore.instance.collection('users').doc(currentUser.uid).set({
      'name': nameCtrl.text.trim(),
      'phone': phoneCtrl.text.trim(),
      'gender': genderCtrl.text.trim(),
      'joined': joinedCtrl.text.trim(),
    }, SetOptions(merge: true));

    if (!mounted) return;
    await loadUserProfile();
    _showPremiumSnackBar('Profile updated successfully.');
  }

  Widget _editField(TextEditingController controller, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        style: const TextStyle(
          color: VertexPalette.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        decoration: _editFieldDecoration(label),
      ),
    );
  }

  InputDecoration _editFieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: VertexPalette.textFaint),
      filled: true,
      fillColor: VertexPalette.deepNavy.withValues(alpha: 0.78),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Colors.white.withValues(alpha: 0.10),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: VertexPalette.primaryBlue),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: VertexPalette.cardBase,
            border: Border.all(
              color: VertexPalette.danger.withValues(alpha: 0.45),
            ),
            boxShadow: [
              BoxShadow(
                color: VertexPalette.danger.withValues(alpha: 0.30),
                blurRadius: 40,
                spreadRadius: 1,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: VertexPalette.danger.withValues(alpha: 0.18),
                  border: Border.all(
                    color: VertexPalette.danger.withValues(alpha: 0.55),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: VertexPalette.danger.withValues(alpha: 0.45),
                      blurRadius: 20,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: VertexPalette.danger,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Sign Out',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Are you sure you want to sign out of your Vertex account?',
                textAlign: TextAlign.center,
                style: VertexPalette.subtle,
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.06),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.14),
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
                    child: ElevatedButton(
                      onPressed: () async {
                        await FirebaseAuthService().signOut();
                        if (!context.mounted) return;
                        Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                          (route) => false,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: VertexPalette.danger,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        elevation: 0,
                        shadowColor: VertexPalette.danger.withValues(
                          alpha: 0.6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Sign Out',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _defaultUserData({
    String? fallbackEmail,
    String name = 'No Profile',
  }) {
    return {
      'name': name,
      'email': fallbackEmail ?? 'No Email',
      'role': 'No Role',
      'company': 'Vertex Industrial',
      'phone': 'No Phone',
      'status': 'Inactive',
      'employeeId': 'N/A',
      'gender': 'No Gender',
      'department': 'No Department',
      'joined': 'No Join Date',
      'selectedAvatar': null,
    };
  }

  String? _readString(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return value.toString();
  }

  String _displayValue(String key, String fallbackValue) {
    final value = _readString(userData?[key]);
    if (value != null && value.isNotEmpty) return value;
    return fallbackValue;
  }
}

class _AvatarPickerSheet extends StatelessWidget {
  const _AvatarPickerSheet({
    required this.selectedAvatar,
    required this.avatarKeys,
    required this.assetPathBuilder,
    required this.onSelected,
  });

  final String? selectedAvatar;
  final List<String> avatarKeys;
  final String Function(String avatarKey) assetPathBuilder;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: BoxDecoration(
        color: VertexPalette.cardBase,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: VertexPalette.primaryBlue.withValues(alpha: 0.22),
            blurRadius: 30,
            offset: const Offset(0, 16),
          ),
          BoxShadow(
            color: VertexPalette.accentMagenta.withValues(alpha: 0.18),
            blurRadius: 34,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Choose Profile Avatar', style: VertexPalette.title),
          const SizedBox(height: 4),
          const Text(
            'Select one of your premium built-in avatars.',
            style: VertexPalette.subtle,
          ),
          const SizedBox(height: 18),
          GridView.builder(
            shrinkWrap: true,
            itemCount: avatarKeys.length,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (context, index) {
              final avatarKey = avatarKeys[index];
              final isSelected = selectedAvatar == avatarKey;

              return GestureDetector(
                onTap: () => onSelected(avatarKey),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: isSelected ? VertexPalette.brandGradient : null,
                    color: isSelected ? null : Colors.white.withValues(alpha: 0.04),
                    border: Border.all(
                      color: isSelected
                          ? Colors.white.withValues(alpha: 0.28)
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: VertexPalette.primaryBlue.withValues(
                                alpha: 0.34,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                            BoxShadow(
                              color: VertexPalette.accentMagenta.withValues(
                                alpha: 0.20,
                              ),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                          ]
                        : null,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: VertexPalette.deepNavy,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: ClipOval(
                            child: Transform.scale(
                              scale: avatarDisplayScale(avatarKey),
                              child: Image.asset(
                                assetPathBuilder(avatarKey),
                                fit: BoxFit.cover,
                                alignment: Alignment.center,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (isSelected)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withValues(alpha: 0.75),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 11,
                              color: VertexPalette.secondaryViolet,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

double avatarDisplayScale(String avatarKey) {
  switch (avatarKey) {
    case 'avatar1':
      return 1.02;
    case 'avatar2':
      return 1.00;
    case 'avatar3':
      return 1.04;
    case 'avatar4':
      return 1.02;
    case 'avatar5':
      return 1.03;
    case 'avatar6':
      return 1.06;
    case 'avatar7':
      return 1.02;
    case 'avatar8':
      return 1.02;
    default:
      return 1.00;
  }
}

