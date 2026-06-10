import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_theme.dart';
import '../services/firebase_auth_service.dart';
import 'root_navigation.dart';

/// -----------------------------------------------------------------------------
/// VERTEX — Secure Workforce Access Platform
/// Premium, futuristic corporate login experience.
///
/// NOTE:
///   - All Firebase auth logic is unchanged.
///   - All navigation is unchanged.
///   - All validation is unchanged.
///   - Only the UI / branding / animations / spacing have been redesigned.
/// -----------------------------------------------------------------------------
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  // ---------------- Brand palette (Vertex) ----------------
  static const Color _kDarkNavy = Color(0xFF0A1026);
  static const Color _kDeepNavy = Color(0xFF060916);
  static const Color _kPrimaryBlue = Color(0xFF18C8FF);
  static const Color _kSecondaryViolet = Color(0xFF7B61FF);
  static const Color _kAccentMagenta = Color(0xFFFF2D9A);
  static const Color _kMutedText = Color(0xFFB6BED6);
  static const Color _kFaintText = Color(0xFF7A84A8);

  static const LinearGradient _kBrandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [_kPrimaryBlue, _kSecondaryViolet, _kAccentMagenta],
    stops: [0.0, 0.55, 1.0],
  );

  static const TextStyle _kFieldInputTextStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: Colors.white,
    letterSpacing: 0.2,
  );

  static const TextStyle _kButtonTextStyle = TextStyle(
    color: Colors.white,
    fontSize: 15,
    fontWeight: FontWeight.w900,
    letterSpacing: 1.9,
  );

  // ---------------- Form state (logic unchanged) ----------------
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _firebaseAuthService = FirebaseAuthService();

  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _isButtonPressed = false;

  static const String _kRememberMeKey = 'login_remember_me';
  static const String _kRememberedEmailKey = 'login_remembered_email';

  // ---------------- Animations ----------------
  late final AnimationController _intro; // staggered reveal
  late final AnimationController _pulse; // glow pulse around logo
  late final AnimationController _float; // gentle logo floating
  late final AnimationController _shimmer; // button shimmer loop
  late final AnimationController _particles; // background light particles

  @override
  void initState() {
    super.initState();

    _emailController.text = '';
    _passwordController.text = '';

    _intro = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..forward();

    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);

    _float = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    )..repeat(reverse: true);

    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _particles = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _emailFocus.addListener(() => setState(() {}));
    _passwordFocus.addListener(() => setState(() {}));
    _emailController.addListener(_handleRememberedEmailChange);

    _loadRememberedLogin();
  }

  @override
  void dispose() {
    _emailController.removeListener(_handleRememberedEmailChange);
    _emailController.dispose();
    _passwordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _intro.dispose();
    _pulse.dispose();
    _float.dispose();
    _shimmer.dispose();
    _particles.dispose();
    super.dispose();
  }

  Future<void> _loadRememberedLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final rememberMe = prefs.getBool(_kRememberMeKey) ?? false;
    final rememberedEmail = prefs.getString(_kRememberedEmailKey) ?? '';

    if (!mounted) return;

    setState(() {
      _rememberMe = rememberMe;
      _emailController.text = rememberMe ? rememberedEmail : '';
    });
  }

  Future<void> _persistRememberedLogin() async {
    final prefs = await SharedPreferences.getInstance();

    if (_rememberMe) {
      await prefs.setBool(_kRememberMeKey, true);
      await prefs.setString(_kRememberedEmailKey, _emailController.text.trim());
      return;
    }

    await prefs.setBool(_kRememberMeKey, false);
    await prefs.remove(_kRememberedEmailKey);
  }

  void _handleRememberedEmailChange() {
    if (_rememberMe) {
      _persistRememberedLogin();
    }
  }

  void _showPremiumSnackBar(String message, {Color? backgroundColor}) {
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
          backgroundColor: backgroundColor ?? const Color(0xFF141D3E),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: _kPrimaryBlue.withValues(alpha: 0.28)),
          ),
        ),
      );
  }

  Future<void> _handleForgotPassword() async {
    _showPremiumSnackBar(
      'Password reset is not available in this prototype version.',
    );
  }

  // ---------------- Auth (logic unchanged) ----------------
  Future<void> _handleLogin() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      _showPremiumSnackBar(
        'Please enter email and password',
        backgroundColor: AppColors.error,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _firebaseAuthService.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      await _persistRememberedLogin();

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RootNavigation()),
        );
      }
    } catch (e) {
      if (mounted) {
        _showPremiumSnackBar(
          e.toString().replaceFirst('Exception: ', ''),
          backgroundColor: AppColors.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // ---------------- Staggered reveal helper ----------------
  Widget _reveal({
    required double start,
    required double end,
    required Widget child,
    double translate = 22,
  }) {
    final anim = CurvedAnimation(
      parent: _intro,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (_, c) => Opacity(
        opacity: anim.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - anim.value) * translate),
          child: c,
        ),
      ),
      child: child,
    );
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final localTheme = Theme.of(context).copyWith(
      scaffoldBackgroundColor: _kDarkNavy,
      inputDecorationTheme: const InputDecorationTheme(
        filled: false,
        fillColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        focusedErrorBorder: InputBorder.none,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: _kPrimaryBlue,
        selectionColor: _kPrimaryBlue.withValues(alpha: 0.30),
        selectionHandleColor: _kPrimaryBlue,
      ),
    );

    return Theme(
      data: localTheme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          backgroundColor: _kDarkNavy,
          body: Stack(
            children: [
              _buildBackdrop(),
              _buildParticles(),
              SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(bottom: bottomInset + 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight:
                          size.height -
                          MediaQuery.of(context).padding.top -
                          MediaQuery.of(context).padding.bottom,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(
                        children: [
                          SizedBox(height: size.height * 0.035),
                          _reveal(start: 0.00, end: 0.45, child: _buildHero()),
                          const SizedBox(height: 26),
                          _reveal(
                            start: 0.20,
                            end: 0.75,
                            translate: 30,
                            child: _buildLoginCard(),
                          ),
                          const SizedBox(height: 22),
                          _reveal(
                            start: 0.55,
                            end: 1.0,
                            child: _buildTrustIndicators(),
                          ),
                          const SizedBox(height: 22),
                          _reveal(start: 0.70, end: 1.0, child: _buildFooter()),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Backdrop (dark luxury gradient + ambient blobs) ----------------
  Widget _buildBackdrop() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            // Base radial vignette
            Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.4),
                  radius: 1.2,
                  colors: [Color(0xFF121A3A), _kDeepNavy],
                ),
              ),
            ),
            // Top-right magenta glow
            Positioned(
              top: -180,
              right: -120,
              child: _blob(360, _kAccentMagenta.withValues(alpha: 0.28)),
            ),
            // Top-left blue glow
            Positioned(
              top: -100,
              left: -140,
              child: _blob(360, _kPrimaryBlue.withValues(alpha: 0.24)),
            ),
            // Bottom violet glow
            Positioned(
              bottom: -200,
              left: -80,
              child: _blob(420, _kSecondaryViolet.withValues(alpha: 0.25)),
            ),
            // Fine grid overlay for tech feel
            Positioned.fill(
              child: CustomPaint(
                painter: _GridPainter(
                  color: Colors.white.withValues(alpha: 0.025),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _blob(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color, Colors.transparent]),
    ),
  );

  // ---------------- Floating particles of light ----------------
  Widget _buildParticles() {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _particles,
          builder: (_, _) {
            return CustomPaint(
              painter: _ParticlePainter(
                progress: _particles.value,
                colors: const [
                  _kPrimaryBlue,
                  _kSecondaryViolet,
                  _kAccentMagenta,
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ---------------- Hero / Branding ----------------
  Widget _buildHero() {
    return Column(
      children: [
        _buildLogoStack(),
        const SizedBox(height: 20),
        // Brand wordmark "VERTEX" with gradient shader
        ShaderMask(
          shaderCallback: (rect) => _kBrandGradient.createShader(rect),
          child: const Text(
            'VERTEX',
            style: TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: 8,
              height: 1.0,
            ),
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Secure Workforce Access Platform',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: _kMutedText,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 16),
        _buildPortalBadge(),
      ],
    );
  }

  Widget _buildLogoStack() {
    return SizedBox(
      width: 220,
      height: 180,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Pulsing halo behind logo
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) {
              final t = Curves.easeInOut.transform(_pulse.value);
              return Container(
                width: 190 + t * 26,
                height: 190 + t * 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      _kPrimaryBlue.withValues(alpha: 0.35 - t * 0.15),
                      _kAccentMagenta.withValues(alpha: 0.18 - t * 0.08),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              );
            },
          ),
          // Secondary subtle glow ring
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) {
              final t = Curves.easeInOut.transform(1 - _pulse.value);
              return Container(
                width: 150 + t * 14,
                height: 150 + t * 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _kPrimaryBlue.withValues(alpha: 0.18 + t * 0.15),
                    width: 1.2,
                  ),
                ),
              );
            },
          ),
          // Floating Vertex logo
          AnimatedBuilder(
            animation: _float,
            builder: (_, child) {
              final dy = math.sin(_float.value * math.pi * 2) * 6;
              return Transform.translate(offset: Offset(0, dy), child: child);
            },
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.03),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _kPrimaryBlue.withValues(alpha: 0.35),
                    blurRadius: 40,
                    spreadRadius: 2,
                  ),
                  BoxShadow(
                    color: _kAccentMagenta.withValues(alpha: 0.22),
                    blurRadius: 60,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(10),
              child: ClipOval(
                child: Image.asset(
                  'assets/images/vertex_logo.png',
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortalBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.07),
            Colors.white.withValues(alpha: 0.02),
          ],
        ),
        border: Border.all(
          color: _kPrimaryBlue.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _kPrimaryBlue.withValues(alpha: 0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (_, _) {
              final t = Curves.easeInOut.transform(_pulse.value);
              return Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _kPrimaryBlue,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: _kPrimaryBlue.withValues(alpha: 0.5 + t * 0.4),
                      blurRadius: 10 + t * 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 10),
          const Text(
            'PROTECTED EMPLOYEE PORTAL',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------- Login Card (glass) ----------------
  Widget _buildLoginCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.03),
          ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.10),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: _kPrimaryBlue.withValues(alpha: 0.18),
            blurRadius: 40,
            spreadRadius: -4,
            offset: const Offset(0, 24),
          ),
          BoxShadow(
            color: _kSecondaryViolet.withValues(alpha: 0.14),
            blurRadius: 60,
            spreadRadius: -8,
            offset: const Offset(0, 32),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Thin top gradient accent line
          Container(
            height: 3,
            width: 52,
            decoration: BoxDecoration(
              gradient: _kBrandGradient,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Authorized Personnel Sign In',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Use your registered credentials to access\nthe secure employee system.',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: _kMutedText,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          _reveal(
            start: 0.35,
            end: 0.75,
            translate: 14,
            child: _buildField(
              controller: _emailController,
              focusNode: _emailFocus,
              label: 'EMPLOYEE EMAIL',
              hint: 'name@company.com',
              icon: Icons.mail_outline_rounded,
              keyboardType: TextInputType.emailAddress,
            ),
          ),
          const SizedBox(height: 14),
          _reveal(
            start: 0.45,
            end: 0.85,
            translate: 14,
            child: _buildField(
              controller: _passwordController,
              focusNode: _passwordFocus,
              label: 'PASSWORD',
              hint: 'Enter your password',
              icon: Icons.lock_outline_rounded,
              obscure: _obscurePassword,
              suffix: IconButton(
                splashRadius: 20,
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: _kFaintText,
                  size: 20,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _reveal(
            start: 0.52,
            end: 0.92,
            translate: 12,
            child: _buildRememberMeRow(),
          ),
          const SizedBox(height: 24),
          _reveal(
            start: 0.60,
            end: 1.0,
            translate: 18,
            child: _buildAccessButton(),
          ),
        ],
      ),
    );
  }

  // ---------------- Premium Input Field ----------------
  Widget _buildField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
  }) {
    final focused = focusNode.hasFocus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: focused ? _kPrimaryBlue : _kFaintText,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: 72),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: focused ? 0.06 : 0.035),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: focused
                  ? _kPrimaryBlue.withValues(alpha: 0.75)
                  : Colors.white.withValues(alpha: 0.08),
              width: focused ? 1.4 : 1,
            ),
            boxShadow: focused
                ? [
                    BoxShadow(
                      color: _kPrimaryBlue.withValues(alpha: 0.28),
                      blurRadius: 20,
                      spreadRadius: -2,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : [],
          ),
          child: Row(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      _kPrimaryBlue.withValues(alpha: focused ? 0.35 : 0.18),
                      _kSecondaryViolet.withValues(
                        alpha: focused ? 0.35 : 0.14,
                      ),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                ),
                child: Icon(
                  icon,
                  color: Colors.white.withValues(alpha: 0.95),
                  size: 19,
                ),
              ),
              // Input
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: Stack(
                    alignment: Alignment.centerLeft,
                    children: [
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: controller,
                        builder: (context, value, child) {
                          if (value.text.isNotEmpty) {
                            return const SizedBox.shrink();
                          }

                          return IgnorePointer(
                            child: Text(
                              hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _kMutedText.withValues(alpha: 0.68),
                                fontWeight: FontWeight.w500,
                                fontSize: 15,
                              ),
                            ),
                          );
                        },
                      ),
                      EditableText(
                        controller: controller,
                        focusNode: focusNode,
                        style: _kFieldInputTextStyle,
                        cursorColor: _kPrimaryBlue,
                        backgroundCursorColor: Colors.white70,
                        keyboardType: keyboardType,
                        obscureText: obscure,
                        autocorrect: false,
                        enableSuggestions: !obscure,
                        maxLines: 1,
                        selectionColor: _kPrimaryBlue.withValues(alpha: 0.30),
                      ),
                    ],
                  ),
                ),
              ),
              if (suffix != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(child: suffix),
                  ),
                ),
              if (suffix == null) const SizedBox(width: 14),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRememberMeRow() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              setState(() => _rememberMe = !_rememberMe);
              await _persistRememberedLogin();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      gradient: _rememberMe ? _kBrandGradient : null,
                      color: _rememberMe
                          ? null
                          : Colors.white.withValues(alpha: 0.04),
                      border: Border.all(
                        color: _rememberMe
                            ? Colors.transparent
                            : Colors.white.withValues(alpha: 0.14),
                      ),
                      boxShadow: _rememberMe
                          ? [
                              BoxShadow(
                                color: _kPrimaryBlue.withValues(alpha: 0.28),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : [],
                    ),
                    child: _rememberMe
                        ? const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 15,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Remember me',
                    style: TextStyle(
                      color: _kMutedText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: _handleForgotPassword,
          style: TextButton.styleFrom(
            foregroundColor: _kPrimaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: Text(
            'Forgot password?',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  // ---------------- Access Portal Button ----------------
  Widget _buildAccessButton() {
    return AnimatedScale(
      scale: _isButtonPressed ? 0.985 : 1,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      child: GestureDetector(
        onTapDown: _isLoading
            ? null
            : (_) => setState(() => _isButtonPressed = true),
        onTapUp: _isLoading
            ? null
            : (_) => setState(() => _isButtonPressed = false),
        onTapCancel: _isLoading
            ? null
            : () => setState(() => _isButtonPressed = false),
        onTap: _isLoading ? null : _handleLogin,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 58,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [_kPrimaryBlue, _kSecondaryViolet, _kAccentMagenta],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            boxShadow: _isLoading
                ? []
                : [
                    BoxShadow(
                      color: _kPrimaryBlue.withValues(alpha: 0.45),
                      blurRadius: 26,
                      spreadRadius: 1,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: _kAccentMagenta.withValues(alpha: 0.32),
                      blurRadius: 36,
                      offset: const Offset(0, 18),
                    ),
                  ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!_isLoading)
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedBuilder(
                    animation: _shimmer,
                    builder: (_, _) {
                      final shimmerOffset = (_shimmer.value * 1.8) - 0.9;
                      return DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(-1.2 + shimmerOffset, -0.2),
                            end: Alignment(-0.2 + shimmerOffset, 0.2),
                            colors: [
                              Colors.white.withValues(alpha: 0.00),
                              Colors.white.withValues(alpha: 0.20),
                              Colors.white.withValues(alpha: 0.00),
                            ],
                            stops: const [0.20, 0.50, 0.80],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              Center(
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('ACCESS PORTAL', style: _kButtonTextStyle),
                          SizedBox(width: 12),
                          Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- Trust Indicators ----------------
  Widget _buildTrustIndicators() {
    return Row(
      children: const [
        Expanded(
          child: _TrustChip(
            icon: Icons.nfc_rounded,
            label: 'NFC\nSecure',
            color: _LoginScreenState._kPrimaryBlue,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _TrustChip(
            icon: Icons.fingerprint_rounded,
            label: 'Biometric\nVerified',
            color: _LoginScreenState._kSecondaryViolet,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _TrustChip(
            icon: Icons.access_time_rounded,
            label: 'Real-Time\nAttendance',
            color: _LoginScreenState._kAccentMagenta,
          ),
        ),
      ],
    );
  }

  // ---------------- Footer ----------------
  Widget _buildFooter() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 1,
              color: Colors.white.withValues(alpha: 0.12),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Restricted to authorized employees only',
                style: TextStyle(
                  color: _kMutedText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            Container(
              width: 36,
              height: 1,
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '© 2025 VERTEX Secure Access',
          style: TextStyle(
            color: _kFaintText.withValues(alpha: 0.85),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.0,
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Trust chip widget
// -----------------------------------------------------------------------------
class _TrustChip extends StatelessWidget {
  const _TrustChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 84,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.05),
            Colors.white.withValues(alpha: 0.015),
          ],
        ),
        border: Border.all(color: color.withValues(alpha: 0.28), width: 1),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.15),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [
                  color.withValues(alpha: 0.85),
                  color.withValues(alpha: 0.45),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.55),
                  blurRadius: 10,
                  spreadRadius: 0.5,
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 16),
          ),
          const SizedBox(height: 5),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              height: 1.1,
              color: Colors.white,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Subtle tech grid overlay
// -----------------------------------------------------------------------------
class _GridPainter extends CustomPainter {
  _GridPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.6;

    const step = 36.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter oldDelegate) =>
      oldDelegate.color != color;
}

// -----------------------------------------------------------------------------
// Soft floating light particles for ambient motion
// -----------------------------------------------------------------------------
class _ParticlePainter extends CustomPainter {
  _ParticlePainter({required this.progress, required this.colors});

  final double progress;
  final List<Color> colors;

  static final List<_Particle> _particles = List.generate(18, (i) {
    final rnd = math.Random(i * 97 + 13);
    return _Particle(
      seedX: rnd.nextDouble(),
      seedY: rnd.nextDouble(),
      radius: 1.2 + rnd.nextDouble() * 2.4,
      speed: 0.3 + rnd.nextDouble() * 0.9,
      phase: rnd.nextDouble() * math.pi * 2,
      colorIndex: i % 3,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in _particles) {
      final t = (progress * p.speed + p.phase) % 1.0;
      final y = (p.seedY - t) % 1.0;
      final dy = (y < 0 ? y + 1 : y) * size.height;
      final dx =
          (p.seedX * size.width) +
          math.sin((progress + p.phase) * math.pi * 2) * 18;

      final color = colors[p.colorIndex];
      final paint = Paint()
        ..color = color.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(dx, dy), p.radius, paint);

      final core = Paint()..color = Colors.white.withValues(alpha: 0.85);
      canvas.drawCircle(Offset(dx, dy), p.radius * 0.45, core);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _Particle {
  _Particle({
    required this.seedX,
    required this.seedY,
    required this.radius,
    required this.speed,
    required this.phase,
    required this.colorIndex,
  });

  final double seedX;
  final double seedY;
  final double radius;
  final double speed;
  final double phase;
  final int colorIndex;
}
