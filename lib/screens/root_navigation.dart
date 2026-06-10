import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../access/door_portal_policy.dart';
import '../core/theme/vertex_palette.dart';
import '../services/user_profile_service.dart';
import '../widgets/premium/premium_bottom_nav_style.dart';
import 'door_access_screen.dart';
import 'employee_list_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';
import 'profile_screen.dart';
import 'staff_attendance_screen.dart';

/// Root shell with a premium dark floating bottom navigation bar.
///
/// Navigation logic is unchanged: an [IndexedStack] keeps each tab's state.
class RootNavigation extends StatefulWidget {
  const RootNavigation({super.key});

  @override
  State<RootNavigation> createState() => _RootNavigationState();
}

class _RootNavigationState extends State<RootNavigation> {
  int _currentIndex = 0;
  int _historyRefreshVersion = 0;
  final _userProfileService = UserProfileService();
  final GlobalKey<HomeScreenState> _homeScreenKey = GlobalKey<HomeScreenState>();
  final ValueNotifier<DoorPortalSnapshot?> _doorPortalSnapshot =
      ValueNotifier<DoorPortalSnapshot?>(null);
  AppUserRole? _role;
  bool _isLoadingRole = true;

  static const PremiumNavItem _doorNavItem = PremiumNavItem(
    icon: Icons.door_front_door_outlined,
    activeIcon: Icons.door_front_door_rounded,
    label: 'Doors',
  );

  @override
  void dispose() {
    _doorPortalSnapshot.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    setState(() => _isLoadingRole = true);
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        if (!mounted) return;
        setState(() {
          _role = AppUserRole.employee;
          _isLoadingRole = false;
        });
        return;
      }

      final profileData = await _userProfileService.resolveUserProfileData(currentUser);
      final canonicalProfile = _userProfileService.buildProfileData(
        profileData,
        authUser: currentUser,
        fallbackEmail: currentUser.email,
      );
      final roleValue = _userProfileService.readString(canonicalProfile['role']);
      if (!mounted) return;
      setState(() {
        _role = _parseRole(roleValue);
        _isLoadingRole = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _role = AppUserRole.employee;
        _isLoadingRole = false;
      });
    }
  }

  AppUserRole _parseRole(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    final compact = normalized.replaceAll(RegExp(r'[^a-z]'), '');

    if (compact == 'productionmanager' ||
        compact == 'manager' ||
        compact == 'admin' ||
        compact == 'administrator' ||
        compact == 'productionlead') {
      return AppUserRole.productionManager;
    }
    if (compact == 'hr' ||
        compact == 'humanresources' ||
        compact == 'humanresource' ||
        compact == 'peopleops') {
      return AppUserRole.hr;
    }
    return AppUserRole.employee;
  }

  _NavConfig _navConfigForRole(AppUserRole role) {
    switch (role) {
      case AppUserRole.productionManager:
        return _NavConfig(
          pages: [
            HomeScreen(
              key: _homeScreenKey,
              doorPortalSnapshot: _doorPortalSnapshot,
            ),
            DoorAccessScreen(
              homeScreenKey: _homeScreenKey,
              doorPortalNotifier: _doorPortalSnapshot,
            ),
            HistoryScreen(key: ValueKey('history_$_historyRefreshVersion')),
            const StaffAttendanceScreen(),
            const ProfileScreen(),
          ],
          items: const [
            PremiumNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
            ),
            _doorNavItem,
            PremiumNavItem(
              icon: Icons.history_outlined,
              activeIcon: Icons.history_rounded,
              label: 'Logs',
            ),
            PremiumNavItem(
              icon: Icons.fact_check_outlined,
              activeIcon: Icons.fact_check_rounded,
              label: 'Attendance',
            ),
            PremiumNavItem(
              icon: Icons.person_outline,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
            ),
          ],
        );
      case AppUserRole.hr:
        return _NavConfig(
          pages: [
            HomeScreen(
              key: _homeScreenKey,
              doorPortalSnapshot: _doorPortalSnapshot,
            ),
            DoorAccessScreen(
              homeScreenKey: _homeScreenKey,
              doorPortalNotifier: _doorPortalSnapshot,
            ),
            HistoryScreen(key: ValueKey('history_$_historyRefreshVersion')),
            const StaffAttendanceScreen(),
            const EmployeeListScreen(),
            const ProfileScreen(),
          ],
          items: const [
            PremiumNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
            ),
            _doorNavItem,
            PremiumNavItem(
              icon: Icons.history_outlined,
              activeIcon: Icons.history_rounded,
              label: 'History',
            ),
            PremiumNavItem(
              icon: Icons.fact_check_outlined,
              activeIcon: Icons.fact_check_rounded,
              label: 'Attendance',
            ),
            PremiumNavItem(
              icon: Icons.groups_outlined,
              activeIcon: Icons.groups_rounded,
              label: 'Staff',
            ),
            PremiumNavItem(
              icon: Icons.person_outline,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
            ),
          ],
        );
      case AppUserRole.employee:
        return _NavConfig(
          pages: [
            HomeScreen(
              key: _homeScreenKey,
              doorPortalSnapshot: _doorPortalSnapshot,
            ),
            DoorAccessScreen(
              homeScreenKey: _homeScreenKey,
              doorPortalNotifier: _doorPortalSnapshot,
            ),
            HistoryScreen(key: ValueKey('history_$_historyRefreshVersion')),
            const ProfileScreen(),
          ],
          items: const [
            PremiumNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
            ),
            _doorNavItem,
            PremiumNavItem(
              icon: Icons.history_outlined,
              activeIcon: Icons.history_rounded,
              label: 'History',
            ),
            PremiumNavItem(
              icon: Icons.person_outline,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingRole || _role == null) {
      return const Scaffold(
        backgroundColor: VertexPalette.darkNavy,
        body: Center(
          child: CircularProgressIndicator(color: VertexPalette.primaryBlue),
        ),
      );
    }

    final config = _navConfigForRole(_role!);
    if (_currentIndex >= config.pages.length) {
      _currentIndex = 0;
    }

    return Scaffold(
      extendBody: true,
      backgroundColor: VertexPalette.darkNavy,
      body: IndexedStack(index: _currentIndex, children: config.pages),
      bottomNavigationBar: PremiumBottomNav(
        currentIndex: _currentIndex,
        onChanged: (i) => setState(() {
          final label = config.items[i].label;
          if (label == 'Logs' || label == 'History') {
            _historyRefreshVersion++;
          }
          _currentIndex = i;
        }),
        items: config.items,
      ),
    );
  }
}

enum AppUserRole {
  productionManager,
  hr,
  employee,
}

class _NavConfig {
  const _NavConfig({
    required this.pages,
    required this.items,
  });

  final List<Widget> pages;
  final List<PremiumNavItem> items;
}
