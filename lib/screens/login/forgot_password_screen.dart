import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';

import 'package:loading_animation_widget/loading_animation_widget.dart';

import '../../services/reset_password_service.dart';

/// Screen where a user enters their login email to request a password-reset email.
///
/// The request goes through [ResetPasswordService] to the server given by [url]
/// and [database]; the screen then shows either the server's message as an error
/// or an "Email Sent!" confirmation. No credentials are collected or stored.
class ResetPasswordScreen extends StatefulWidget {
  /// Address of the Odoo server to send the request to; an empty address is sent when null.
  final String? url;

  /// Database the account belongs to; an empty name is sent when null.
  final String? database;

  const ResetPasswordScreen({
    super.key,
    this.url,
    this.database,
  });

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

/// State for [ResetPasswordScreen]: owns the form, the request progress and the success animation.
class _ResetPasswordScreenState extends State<ResetPasswordScreen>
    with TickerProviderStateMixin {
  /// Key used to validate the email form.
  final _formKey = GlobalKey<FormState>();

  /// Controller for the email field.
  final _emailController = TextEditingController();

  /// Whether a reset request is in flight, which disables the form and shows progress.
  bool _isLoading = false;

  /// Whether the email field validates on every change; becomes true after the first submit attempt.
  bool _shouldValidate = false;

  /// Whether the email is empty or malformed, which turns the field border red.
  bool _emailHasError = false;

  /// Failure message to show, or null when there is none.
  String? _errorMessage;

  /// Confirmation message from the server, or null until a request succeeds.
  String? _successMessage;

  /// Drives the entrance animation of the success card.
  late AnimationController _successAnimationController;

  /// Fade-in of the success card.
  late Animation<double> _successFadeAnimation;

  /// Slide-up of the success card.
  late Animation<Offset> _successSlideAnimation;

  @override
  void initState() {
    super.initState();
    _successAnimationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _successFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _successAnimationController,
      curve: Curves.easeInOut,
    ));

    _successSlideAnimation = Tween<Offset>(
      begin: const Offset(0.0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _successAnimationController,
      curve: Curves.easeOutBack,
    ));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _successAnimationController.dispose();
    super.dispose();
  }

  /// Validates the email and asks [ResetPasswordService] to send the reset email.
  ///
  /// On an invalid email, gives haptic feedback and stops. Otherwise sets the
  /// success or error message from the service result, plays the success animation
  /// and gives haptic feedback. Any unexpected exception becomes a generic error
  /// message. Does nothing visible if the screen was disposed meanwhile.
  Future<void> _sendResetEmail() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _shouldValidate = true;
      _errorMessage = null;
      _successMessage = null;
    });

    final formValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _emailHasError = _emailController.text.trim().isEmpty ||
          !ResetPasswordService.isValidEmail(_emailController.text.trim());
    });

    if (!formValid) {
      await HapticFeedback.lightImpact();
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final result = await ResetPasswordService.sendResetPasswordEmail(
        serverUrl: widget.url ?? '',
        database: widget.database ?? '',
        login: _emailController.text.trim(),
      );

      if (!mounted) return;

      if (result['success'] == true) {
        setState(() {
          _successMessage = result['message'];
          _errorMessage = null;
        });
        _successAnimationController.forward();
        await HapticFeedback.selectionClick();
      } else {
        setState(() {
          _errorMessage = result['message'];
          _successMessage = null;
        });
        await HapticFeedback.heavyImpact();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'An unexpected error occurred. Please try again.';
        _successMessage = null;
      });
      await HapticFeedback.heavyImpact();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !_isLoading,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {},
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.grey[50],
        body: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF2C2C2C) : Colors.grey[50],
                  image: DecorationImage(
                    image: AssetImage('assets/loginbg.png'),
                    fit: BoxFit.cover,
                    colorFilter: ColorFilter.mode(
                      isDark
                          ? Colors.black.withValues(alpha: 1)
                          : Colors.white.withValues(alpha: 1),
                      BlendMode.dstATop,
                    ),
                  ),
                ),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _buildHeader(),
                            const SizedBox(height: 48),
                            if (_successMessage != null)
                              AnimatedBuilder(
                                animation: _successAnimationController,
                                builder: (context, child) {
                                  return SlideTransition(
                                    position: _successSlideAnimation,
                                    child: FadeTransition(
                                      opacity: _successFadeAnimation,
                                      child: _buildSuccessMessage(),
                                    ),
                                  );
                                },
                              ),
                            if (_successMessage == null) ...[
                              _buildForm(),
                            ] else ...[
                              const SizedBox(height: 32),
                              _buildBackToLoginButton(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              top: 0,
              left: 0,
              child: SafeArea(
                bottom: false,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    splashColor: Colors.white24,
                    highlightColor: Colors.white10,
                    borderRadius: BorderRadius.circular(32),
                    // Matches PopScope(canPop: !_isLoading): the arrow must
                    // not escape the screen while a send is in flight.
                    onTap:
                        _isLoading ? null : () => Navigator.of(context).pop(),
                    child: Container(
                      height: 64,
                      width: 64,
                      alignment: Alignment.center,
                      child: Icon(
                        HugeIcons.strokeRoundedArrowLeft01,
                        color: _isLoading ? Colors.white54 : Colors.white,
                        size: 24,
                      ),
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

  /// Builds the title, subtitle and, when a server address is known, the server line.
  Widget _buildHeader() {
    return Column(
      children: [
        Icon(
          HugeIcons.strokeRoundedLockPassword,
          color: Colors.white,
          size: 48,
        ),
        const SizedBox(height: 24),
        Text(
          'Reset Password',
          style: GoogleFonts.montserrat(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Text(
          'Enter your email address and we\'ll send you a link to reset your password',
          style: GoogleFonts.manrope(
            fontSize: 14,
            color: Colors.white70,
            height: 1.4,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
        if (widget.url != null) ...[
          const SizedBox(height: 16),
          Text(
            'Server: ${widget.url}',
            style: GoogleFonts.manrope(
              fontSize: 12,
              color: Colors.white60,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  /// Builds the email form with the Send button and any error message.
  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            enabled: !_isLoading,
            autovalidateMode: _shouldValidate
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            validator: (value) {
              if (!_shouldValidate) return null;
              if (value == null || value.trim().isEmpty) {
                return 'Email is required';
              }
              return null;
            },
            onChanged: (value) {
              setState(() {
                _emailHasError = value.trim().isEmpty ||
                    !ResetPasswordService.isValidEmail(value.trim());
                if (_errorMessage != null) {
                  _errorMessage = null;
                }
              });
            },
            cursorColor: Colors.black,
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.black,
            ),
            decoration: InputDecoration(
              hintText: 'Email Address',
              hintStyle: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Colors.black.withValues(alpha: .4),
              ),
              prefixIcon: Icon(HugeIcons.strokeRoundedMail01, size: 20),
              prefixIconColor: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? Colors.black26
                    : Colors.black54,
              ),
              suffixIcon: _emailHasError
                  ? Icon(Icons.error_outline, color: Colors.red, size: 20)
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              errorStyle: const TextStyle(color: Colors.white),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.red[900]!, width: 1.0),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 24),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: _errorMessage != null ? 48 : 0,
            child: _errorMessage != null
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          HugeIcons.strokeRoundedAlertCircle,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: GoogleFonts.manrope(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _sendResetEmail,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.black.withValues(alpha: .75),
                disabledForegroundColor: Colors.white,
                overlayColor: Colors.transparent,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Sending',
                          style: GoogleFonts.manrope(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 12),
                        LoadingAnimationWidget.staggeredDotsWave(
                          color: Colors.white,
                          size: 28,
                        ),
                      ],
                    )
                  : Text(
                      'Send',
                      style: GoogleFonts.manrope(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// Builds the "Email Sent!" confirmation card shown after a successful request.
  Widget _buildSuccessMessage() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(
            HugeIcons.strokeRoundedCheckmarkCircle02,
            color: Colors.green,
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            'Email Sent!',
            style: GoogleFonts.montserrat(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _successMessage!,
            style: GoogleFonts.manrope(
              fontSize: 14,
              color: Colors.white70,
              height: 1.4,
              fontWeight: FontWeight.w400,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  /// Builds the button that returns to the login screen.
  Widget _buildBackToLoginButton() {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: () => Navigator.of(context).pop(),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.black.withValues(alpha: .75),
          disabledForegroundColor: Colors.white,
          overlayColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          'Back to Login',
          style: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
