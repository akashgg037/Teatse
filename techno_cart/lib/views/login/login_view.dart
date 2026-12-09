import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:techno_cart/models/user_model.dart';
import 'package:techno_cart/responsive.dart';
import 'package:techno_cart/services/auth_service.dart';
import 'package:techno_cart/services/document_settings_service.dart';
import 'package:techno_cart/typography.dart';
import 'package:techno_cart/widget/bttnicon_widget.dart';
import 'package:techno_cart/widget/fieldheading_widget.dart';
import 'package:techno_cart/widget/text_field_widget.dart';
import 'package:techno_cart/widget/text_widget.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _pinFormKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _pinController = TextEditingController();
  final _mobileController = TextEditingController();
  final _otpController = TextEditingController();

  bool _rememberEmail = true;
  bool _obscurePassword = true;
  bool _obscurePin = true;
  bool _isLoading = false;
  bool _isPinMode = true; // Mobile/tablet defaults to Operator PIN Mode
  bool _isOtpMode = false; // Toggle between Password and Mobile OTP Login
  bool _otpSent = false;
  String? _errorMessage;
  String? _successMessage;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _loadSavedEmail();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _animController.forward();
  }

  Future<void> _loadSavedEmail() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedEmail = prefs.getString('saved_login_email');
      final remember = prefs.getBool('remember_login_email') ?? true;
      if (savedEmail != null && savedEmail.isNotEmpty && remember) {
        if (mounted) {
          setState(() {
            _identifierController.text = savedEmail;
            _rememberEmail = true;
          });
        }
      } else if (!remember) {
        if (mounted) {
          setState(() {
            _rememberEmail = false;
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _animController.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    _pinController.dispose();
    _mobileController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin({bool isDesktop = false}) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      if (_rememberEmail) {
        await prefs.setString('saved_login_email', _identifierController.text.trim());
        await prefs.setBool('remember_login_email', true);
      } else {
        await prefs.remove('saved_login_email');
        await prefs.setBool('remember_login_email', false);
      }

      final UserModel? user = await AuthService.login(
        _identifierController.text,
        _passwordController.text,
        isDesktop: isDesktop,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (user != null) {
        _showSuccessSnackbar(user.name);
        DocumentSettingsService.fetchSettings();
        final role = (user.role ?? '').toLowerCase();
        final targetRoute = role == 'operator' ? '/orders/planning' : '/dashboard';
        Navigator.pushReplacementNamed(context, targetRoute, arguments: user);
      } else {
        setState(() {
          _errorMessage = 'Invalid Email/Employee ID or Password.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _handlePinLogin() async {
    if (!_pinFormKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final UserModel? user = await AuthService.pinLogin(_pinController.text);

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (user != null) {
        _showSuccessSnackbar(user.name);
        DocumentSettingsService.fetchSettings();
        Navigator.pushReplacementNamed(context, '/orders/planning', arguments: user);
      } else {
        setState(() {
          _errorMessage = 'Invalid PIN Code. Please try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _handleSendOtp() async {
    final mobile = _mobileController.text.trim();
    if (mobile.isEmpty || mobile.length < 10) {
      setState(() {
        _errorMessage = 'Please enter a valid 10-digit mobile number';
        _successMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final res = await AuthService.sendOtp(mobile);
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (res['success'] == true) {
        setState(() {
          _otpSent = true;
          _successMessage = res['message'];
        });
      } else {
        setState(() {
          _errorMessage = res['message'] ?? 'Failed to send OTP';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  Future<void> _handleVerifyOtp({bool isDesktop = false}) async {
    final mobile = _mobileController.text.trim();
    final otp = _otpController.text.trim();

    if (mobile.isEmpty || mobile.length < 10) {
      setState(() {
        _errorMessage = 'Please enter a valid 10-digit mobile number';
      });
      return;
    }

    if (otp.isEmpty || otp.length < 4) {
      setState(() {
        _errorMessage = 'Please enter the OTP code sent to your mobile';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final UserModel? user = await AuthService.verifyOtp(
        mobile,
        otp,
        isDesktop: isDesktop,
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      if (user != null) {
        _showSuccessSnackbar(user.name);
        DocumentSettingsService.fetchSettings();
        final role = (user.role ?? '').toLowerCase();
        final targetRoute = role == 'operator' ? '/orders/planning' : '/dashboard';
        Navigator.pushReplacementNamed(context, targetRoute, arguments: user);
      } else {
        setState(() {
          _errorMessage = 'Invalid OTP code. Please check and try again.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _showSuccessSnackbar(String username) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: success,
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 8),
            TextWidget(
              text: 'Welcome, $username!',
              color: Colors.white,
              fontWeight: semiBold,
              fontsize: bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: lightBg,
      body: SafeArea(
        left: false,
        right: false,
        child: Stack(
          children: [
            Builder(
              builder: (context) {
                if (Responsive.isMobile(context)) {
                  return _buildMobileLayout(context);
                }
                if (kIsWeb && Responsive.isDesktop(context)) {
                  return _buildDesktopLayout(context);
                }
                return _buildTabletLayout(context);
              },
            ),
            if (_isLoading)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withOpacity(0.45),
                  child: Center(
                    child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.18),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(pri),
                          strokeWidth: 3.5,
                        ),
                        const SizedBox(height: 18),
                        TextWidget(
                          text: _isPinMode ? 'Logging' : 'Logging in to Techno Hands...',
                          fontsize: 14,
                          fontWeight: bold,
                          color: priText,
                        ),
                        const SizedBox(height: 4),
                        TextWidget(
                          text: 'Please wait a moment',
                          fontsize: 11.5,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
        ),
      ),
    );
  }

  // ─── MOBILE LAYOUT ───────────────────────────────────────────────────────
  Widget _buildMobileLayout(BuildContext context) {
    return SingleChildScrollView(
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 60),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _buildLogoSection(),
                const SizedBox(height: 30),
                _isPinMode ? _buildOperatorPinCard(context) : _buildLoginCard(context, isDesktop: false),
                const SizedBox(height: 24),
                _buildVersionText(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── TABLET LAYOUT ───────────────────────────────────────────────────────
  Widget _buildTabletLayout(BuildContext context) {
    return Center(
      child: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 60),
                child: Column(
                  children: [
                    _buildLogoSection(),
                    const SizedBox(height: 30),
                    _isPinMode ? _buildOperatorPinCard(context) : _buildLoginCard(context, isDesktop: false),
                    const SizedBox(height: 24),
                    _buildVersionText(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ─── DESKTOP LAYOUT ──────────────────────────────────────────────────────
  Widget _buildDesktopLayout(BuildContext context) {
    return Row(
      children: [
        // Left — Brand Panel
        Expanded(
          flex: 5,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [pri, buttonNavyDark],
              ),
            ),
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildLogoIcon(size: 320),
                      const SizedBox(height: 12),
                      TextWidget(
                        text: 'Techno Hands ERP',
                        fontsize: headlineMedium,
                        fontWeight: bold,
                        color: Colors.white,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      TextWidget(
                        text: 'The Perfection In Right Hands',
                        fontsize: bodyLarge,
                        fontWeight: medium,
                        color: Colors.white70,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        // Right — Login Form
        Expanded(
          flex: 4,
          child: Container(
            color: priBg,
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: Center(
                  child: SizedBox(
                    width: 400,
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: Column(
                          children: [
                            _buildLoginCard(context, isDesktop: true),
                            const SizedBox(height: 24),
                            _buildVersionText(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── LOGO SECTION ────────────────────────────────────────────────────────
  Widget _buildLogoSection() {
    return Column(
      children: [
        _buildLogoIcon(size: 140),
        const SizedBox(height: 16),
        TextWidget(
          text: 'Techno Hands ERP',
          fontsize: titleLarge,
          fontWeight: bold,
          color: pri,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        TextWidget(
          text: 'The Perfection In Right Hands',
          fontsize: bodyMedium,
          fontWeight: medium,
          color: secText,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildLogoIcon({double size = 120}) {
    return Image.asset(
      'assest/TechnoHandsLogo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Icon(
        Icons.settings_applications_rounded,
        color: ter,
        size: size * 0.7,
      ),
    );
  }

  // ─── OPERATOR PIN LOGIN CARD (MOBILE & TABLET VIEW) ──────────────────────────
  Widget _buildOperatorPinCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: shadowColor,
            blurRadius: 24,
            spreadRadius: 2,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _pinFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: pri.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.pin_rounded, color: pri, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextWidget(
                          text: 'Operator Login',
                          fontsize: headlineSmall,
                          fontWeight: bold,
                          color: priText,
                        ),
                        TextWidget(
                          text: 'Enter your 4-digit PIN code',
                          fontsize: bodySmall,
                          fontWeight: normal,
                          color: secText,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ── PIN Input Field ──
              Headingtextwidget(text1: 'PIN Code', text3: '*'),
              const SizedBox(height: 8),
              InputTextField(
                controller: _pinController,
                enabled: true,
                isValidatorEnable: true,
                hintText: 'Enter your PIN (e.g. 1234)',
                prefixIcon: Icons.lock_outline_rounded,
                keyboardType: TextInputType.number,
                obscureText: _obscurePin,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePin
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: hintColor,
                  ),
                  onPressed: () => setState(() => _obscurePin = !_obscurePin),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your Operator PIN';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // ── Error Banner ──
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: error.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: error.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextWidget(
                          text: _errorMessage,
                          fontsize: bodySmall,
                          fontWeight: medium,
                          color: error,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ── PIN Login Button ──
              GestureDetector(
                onTap: _isLoading ? null : _handlePinLogin,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _isLoading
                          ? [buttonDisabled, buttonDisabled]
                          : [pri, buttonNavyLight],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _isLoading
                        ? []
                        : [
                            BoxShadow(
                              color: pri.withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Center(
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : BttnIconWidget(
                            height: 52,
                            width: double.infinity,
                            containerColor: Colors.transparent,
                            text: 'Login',
                            icon: Icons.login_rounded,
                            txtColor: Colors.white,
                            iconColor: Colors.white,
                            fontSize: bodyLarge,
                            iconSize: 20,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // ── Switch to Staff / Admin Login ──
              Center(
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _isPinMode = false;
                      _errorMessage = null;
                    });
                  },
                  icon: Icon(Icons.admin_panel_settings_outlined, size: 18, color: pri),
                  label: TextWidget(
                    text: 'Staff / Admin Login (Email & Password)',
                    fontsize: bodySmall,
                    fontWeight: semiBold,
                    color: pri,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── LOGIN CARD (STANDARD EMAIL/PASSWORD & MOBILE OTP) ──────────────────────
  Widget _buildLoginCard(BuildContext context, {bool isDesktop = false}) {
    return Container(
      decoration: BoxDecoration(
        color: priBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: shadowColor,
            blurRadius: 24,
            spreadRadius: 2,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextWidget(
                text: 'Welcome Back',
                fontsize: headlineSmall,
                fontWeight: bold,
                color: priText,
              ),
              const SizedBox(height: 4),
              TextWidget(
                text: isDesktop
                    ? 'Sign in to continue (Staff & Managers)'
                    : 'Sign in with Password or Mobile OTP',
                fontsize: bodyMedium,
                fontWeight: normal,
                color: secText,
              ),
              const SizedBox(height: 20),

              // ── Login Mode Toggle (Password vs Mobile OTP) ──
              Container(
                decoration: BoxDecoration(
                  color: pri.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isOtpMode = false;
                            _errorMessage = null;
                            _successMessage = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isOtpMode ? priBg : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: !_isOtpMode
                                ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                : [],
                          ),
                          child: Center(
                            child: TextWidget(
                              text: 'Password Login',
                              fontsize: bodySmall,
                              fontWeight: !_isOtpMode ? bold : medium,
                              color: !_isOtpMode ? pri : secText,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _isOtpMode = true;
                            _errorMessage = null;
                            _successMessage = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isOtpMode ? priBg : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: _isOtpMode
                                ? const [BoxShadow(color: shadowColor, blurRadius: 4)]
                                : [],
                          ),
                          child: Center(
                            child: TextWidget(
                              text: 'Mobile OTP Login',
                              fontsize: bodySmall,
                              fontWeight: _isOtpMode ? bold : medium,
                              color: _isOtpMode ? pri : secText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (!_isOtpMode) ...[
                // ── Standard Password Login Fields ──
                Headingtextwidget(text1: 'Email / Employee ID', text3: '*'),
                const SizedBox(height: 8),
                InputTextField(
                  controller: _identifierController,
                  enabled: true,
                  isValidatorEnable: true,
                  hintText: 'e.g. admin@technohand.com',
                  prefixIcon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter Email or Employee ID';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),

                Headingtextwidget(text1: 'Password', text3: '*'),
                const SizedBox(height: 8),
                InputTextField(
                  controller: _passwordController,
                  enabled: true,
                  isValidatorEnable: true,
                  hintText: 'Enter your password',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: _obscurePassword,
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: hintColor,
                    ),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Please enter your password';
                    }
                    if (val.trim().length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    SizedBox(
                      height: 20,
                      width: 20,
                      child: Checkbox(
                        value: _rememberEmail,
                        activeColor: pri,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        onChanged: (val) {
                          setState(() => _rememberEmail = val ?? false);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _rememberEmail = !_rememberEmail),
                      child: TextWidget(
                        text: 'Remember Email ID',
                        fontsize: bodySmall,
                        fontWeight: medium,
                        color: priText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ] else ...[
                // ── Mobile OTP Login Fields ──
                if (!_otpSent) ...[
                  Headingtextwidget(text1: 'Mobile Number', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _mobileController,
                    enabled: true,
                    isValidatorEnable: true,
                    hintText: 'e.g. 9876543210',
                    prefixIcon: Icons.phone_android_rounded,
                    keyboardType: TextInputType.phone,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter 10-digit mobile number';
                      }
                      if (val.trim().length < 10) {
                        return 'Mobile number must be at least 10 digits';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),
                ] else ...[
                  Headingtextwidget(text1: 'Mobile Number', text3: ''),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _mobileController,
                    enabled: false,
                    hintText: 'Mobile Number',
                    prefixIcon: Icons.phone_android_rounded,
                  ),
                  const SizedBox(height: 16),

                  Headingtextwidget(text1: 'OTP Code', text3: '*'),
                  const SizedBox(height: 8),
                  InputTextField(
                    controller: _otpController,
                    enabled: true,
                    isValidatorEnable: true,
                    hintText: 'Enter 6-digit OTP',
                    prefixIcon: Icons.lock_clock_outlined,
                    keyboardType: TextInputType.number,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter the 6-digit OTP code';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      GestureDetector(
                        onTap: _isLoading ? null : _handleSendOtp,
                        child: TextWidget(
                          text: 'Resend OTP',
                          fontsize: bodySmall,
                          fontWeight: semiBold,
                          color: pri,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _otpSent = false;
                            _otpController.clear();
                            _errorMessage = null;
                            _successMessage = null;
                          });
                        },
                        child: TextWidget(
                          text: 'Change Number',
                          fontsize: bodySmall,
                          fontWeight: medium,
                          color: secText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ],

              // ── Success Banner ──
              if (_successMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: success.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: success.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, color: success, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextWidget(
                          text: _successMessage,
                          fontsize: bodySmall,
                          fontWeight: medium,
                          color: success,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ── Error Banner ──
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: error.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: error.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextWidget(
                          text: _errorMessage,
                          fontsize: bodySmall,
                          fontWeight: medium,
                          color: error,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              const SizedBox(height: 8),

              // ── Submit Button ──
              GestureDetector(
                onTap: _isLoading
                    ? null
                    : () {
                        if (!_isOtpMode) {
                          _handleLogin(isDesktop: isDesktop);
                        } else if (!_otpSent) {
                          _handleSendOtp();
                        } else {
                          _handleVerifyOtp(isDesktop: isDesktop);
                        }
                      },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: double.infinity,
                  height: 52,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: _isLoading
                          ? [buttonDisabled, buttonDisabled]
                          : [pri, buttonNavyLight],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: _isLoading
                        ? []
                        : [
                            BoxShadow(
                              color: pri.withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                  ),
                  child: Center(
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : BttnIconWidget(
                            height: 52,
                            width: double.infinity,
                            containerColor: Colors.transparent,
                            text: !_isOtpMode
                                ? 'Login'
                                : (!_otpSent ? 'Send OTP' : 'Verify & Login'),
                            icon: !_isOtpMode
                                ? Icons.login_rounded
                                : (!_otpSent
                                    ? Icons.sms_rounded
                                    : Icons.verified_user_rounded),
                            txtColor: Colors.white,
                            iconColor: Colors.white,
                            fontSize: bodyLarge,
                            iconSize: 20,
                          ),
                  ),
                ),
              ),

              // ── Switch back to Operator PIN Login (Mobile/Tablet only) ──
              if (!isDesktop) ...[
                const SizedBox(height: 20),
                Center(
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _isPinMode = true;
                        _errorMessage = null;
                        _successMessage = null;
                      });
                    },
                    icon: Icon(Icons.pin_rounded, size: 18, color: pri),
                    label: TextWidget(
                      text: 'Switch to Operator PIN Login',
                      fontsize: bodySmall,
                      fontWeight: semiBold,
                      color: pri,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ─── FOOTER ──────────────────────────────────────────────────────────────
  Widget _buildVersionText() {
    return TextWidget(
      text: 'v1.0.0  ·  Techno Hands ERP',
      fontsize: bodySmall,
      fontWeight: normal,
      color: hintColor,
      textAlign: TextAlign.center,
    );
  }
}
