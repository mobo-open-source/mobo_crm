import 'dart:async';
import 'dart:math' as math;

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hugeicons/hugeicons.dart';

/// A reusable layout wrapper for authentication screens (Login, OTP, Reset, etc).
///
/// This widget:
/// - Renders a themed background with an optional image
/// - Shows the app logo and title at the top
/// - Centers the provided [child] widget in a constrained container
/// - Applies a custom [InputDecorationTheme] for form fields
/// - Optionally displays a floating [backButton]
///
/// Used to keep all auth screens visually consistent.
class LoginLayout extends StatelessWidget {
  /// Heading shown above the form.
  final String title;

  /// Supporting line shown under [title].
  final String subtitle;

  /// The form content, themed so its fields use the login look.
  final Widget child;

  /// Optional widget drawn over the page, normally a [Positioned] back arrow.
  final Widget? backButton;

  const LoginLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.backButton,
  });

  /// Below this height a phone on its side is too short for a header pinned
  /// above the form.
  static const double _shortScreenHeight = 500;

  /// Wraps the form so every field underneath picks up the login look.
  Widget _themedForm(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
              errorStyle: const TextStyle(color: Colors.white),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.red[900]!, width: 1.0),
              ),
              focusedErrorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white, width: 1.5),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // A phone on its side has no room for a header pinned above the form, so
    // the header scrolls with the form as one page.
    final compact =
        MediaQuery.orientationOf(context) == Orientation.landscape &&
            MediaQuery.sizeOf(context).height < _shortScreenHeight;

    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[950] : Colors.grey[50],
              image: DecorationImage(
                image: AssetImage('assets/loginbg.png'),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  isDark
                      ? Colors.black.withValues(alpha: 1)
                      : Colors.white.withValues(alpha: 1),
                  BlendMode.dstATop,
                ),
                onError: (exception, stackTrace) {},
              ),
            ),
          ),
        ),
        if (compact)
          Positioned.fill(
            child: _LoginCompactBody(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(fit: BoxFit.scaleDown, child: _buildAppHeader()),
                  const SizedBox(height: 16),
                  _buildSignInHeader(),
                  const SizedBox(height: 24),
                  _themedForm(context),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, viewportConstraints) {
              return Column(
                children: [
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 68),
                      child: _buildAppHeader(),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: ConstrainedBox(
                        // Less the room the header above takes.
                        constraints: BoxConstraints(
                          minHeight: math.max(
                            0,
                            viewportConstraints.maxHeight - 180,
                          ),
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 400),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildSignInHeader(),
                                  const SizedBox(height: 40),
                                  _themedForm(context),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        if (backButton != null) backButton!,
      ]),
    );
  }

  /// Height of the handshake logo. It fills its whole 726×617 canvas, so this
  /// is the height of the artwork itself.
  static const double _logoHeight = 32;

  /// The logo and the "mobo crm" wordmark at the top of the screen.
  Widget _buildAppHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // "mobo crm" has no descenders but YaroRg reserves room for them, so
        // the letters sit ~4px above the centre of the text box; the bottom
        // padding lifts the logo by the same amount.
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Image.asset(
            'assets/whitecrm.png',
            height: _logoHeight,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return const Icon(
                Icons.business,
                color: Colors.white,
                size: _logoHeight,
              );
            },
          ),
        ),
        const SizedBox(width: 12),
        const Text(
          'mobo crm',
          style: TextStyle(
            fontFamily: 'YaroRg',
            fontSize: 28,
            color: Colors.white,
          ),
        ),
      ],
    );
  }

  /// Builds the [title] and [subtitle] block shown above the form.
  Widget _buildSignInHeader() {
    return Column(
      children: [
        Text(
          title,
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.w600,
            color: Colors.white,
            fontSize: 22,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: GoogleFonts.manrope(
            color: Colors.white70,
            fontSize: 14,
            fontWeight: FontWeight.w400,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// The landscape body of the auth screens: one page that scrolls as a whole,
/// header and form stacked in a single column.
///
/// A phone on its side is only ~300-400dp tall, too short to pin a header
/// above the form. Here the header is part of the same scroll as the form, so
/// with the keyboard up the page scrolls to the focused field and the button.
/// The column is centred and capped to a readable width, sits inside the safe
/// area so nothing hides behind a notch, and is vertically centred when it
/// fits.
class _LoginCompactBody extends StatelessWidget {
  /// The header and form column to scroll as one page.
  final Widget child;

  const _LoginCompactBody({required this.child});

  /// Padding around the scrolling column; its vertical part is subtracted from the minimum height.
  static const _padding = EdgeInsets.fromLTRB(24, 12, 24, 16);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: _padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0, constraints.maxHeight - _padding.vertical),
              ),
              child: Align(
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: child,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A styled text form field used in authentication screens.
///
/// Supports:
/// - Prefix icon and optional suffix icon
/// - Validation and autovalidation
/// - Obscured text (for passwords)
/// - Disabled state
/// - Autofocus and autofill hints
///
/// Automatically displays an error icon when [hasError] is true.
class LoginTextField extends StatelessWidget {
  /// Controller that holds the field text.
  final TextEditingController controller;

  /// Placeholder shown while the field is empty.
  final String hint;

  /// Icon drawn at the start of the field.
  final IconData prefixIcon;
  final TextInputType? keyboardType;

  /// Whether the text is masked, as for a password.
  final bool obscureText;

  /// Whether the field accepts input; a disabled field is dimmed.
  final bool enabled;
  final String? Function(String?)? validator;

  /// Optional widget drawn at the end of the field, such as a show-password toggle.
  final Widget? suffixIcon;

  /// Whether to draw the field in its error state with an error icon.
  final bool hasError;
  final ValueChanged<String>? onChanged;
  final AutovalidateMode? autovalidateMode;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Hints for the platform autofill service, such as `AutofillHints.username`.
  final List<String>? autofillHints;

  const LoginTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.keyboardType,
    this.obscureText = false,
    this.enabled = true,
    this.validator,
    this.suffixIcon,
    this.hasError = false,
    this.onChanged,
    this.autovalidateMode,
    this.focusNode,
    this.autofocus = false,
    this.autofillHints,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      cursorColor: Colors.black,
      style: GoogleFonts.manrope(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: Colors.black,
      ),
      controller: controller,
      autofillHints: autofillHints,
      focusNode: focusNode,
      autofocus: autofocus,
      keyboardType: keyboardType,
      obscureText: obscureText,
      enabled: enabled,
      validator: validator,
      autovalidateMode: autovalidateMode,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.manrope(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: Colors.black.withValues(alpha: .4)),
        prefixIcon: Icon(prefixIcon, size: 20),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? Colors.black26
              : Colors.black54,
        ),
        suffixIcon: hasError
            ? Icon(
                Icons.error_outline,
                color: Colors.red,
                size: 20,
              )
            : suffixIcon,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      ),
    );
  }
}

/// A dropdown form field for selecting a database or environment.
///
/// Features:
/// - Removes duplicate values from [items]
/// - Displays validation errors using a suffix icon
/// - Can be disabled by passing null to [onChanged]
/// - Styled to match other login form fields
///
/// Useful for selecting a database fetched from server.
class LoginDropdownField extends StatelessWidget {
  /// Placeholder shown while nothing is selected.
  final String hint;

  /// Currently selected item, or null when none is selected.
  final String? value;

  /// Options offered in the menu.
  final List<String> items;

  /// Called with the selected item; the field is disabled when null.
  final void Function(String?)? onChanged;
  final String? Function(String?)? validator;

  /// Whether to draw the field in its error state.
  final bool hasError;
  final AutovalidateMode? autovalidateMode;

  const LoginDropdownField({
    super.key,
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.validator,
    this.hasError = false,
    this.autovalidateMode,
  });

  @override
  Widget build(BuildContext context) {
    final uniqueItems = items.toSet().toList();
    final safeValue = uniqueItems.contains(value) ? value : null;
    final bool isEnabled = onChanged != null;

    return DropdownButtonHideUnderline(
      child: DropdownButtonFormField2<String>(
        value: safeValue,
        isExpanded: true,
        hint: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            hint,
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.black.withValues(alpha: .4),
            ),
          ),
        ),
        decoration: InputDecoration(
          enabled: isEnabled,
          prefixIcon: const Icon(Icons.storage, size: 20),
          prefixIconColor: WidgetStateColor.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? Colors.black26
                : Colors.black54,
          ),
          // With a prefix icon the start padding is unused: the value sits
          // just after the icon, as in the text fields above.
          contentPadding: const EdgeInsets.fromLTRB(0, 14, 14, 14),
          suffixIcon: (hasError && (safeValue == null || safeValue.isEmpty))
              ? Icon(
                  HugeIcons.strokeRoundedAlertCircle,
                  color: Colors.red[900],
                  size: 20,
                )
              : null,
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
        items: uniqueItems.map((String item) {
          return DropdownMenuItem<String>(
            value: item,
            child: Text(
              item,
              style: GoogleFonts.manrope(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: Colors.black,
              ),
            ),
          );
        }).toList(),
        onChanged: isEnabled ? onChanged : null,
        validator: validator,
        // A set width drops the 16px inset dropdown_button2 otherwise puts
        // around the value, so it starts just after the icon. The field
        // already fills its row, so this changes neither its size nor the
        // menu's.
        buttonStyleData: const ButtonStyleData(width: double.infinity),
        dropdownStyleData: DropdownStyleData(
          maxHeight: 200,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.white,
          ),
          offset: const Offset(0, -4),
        ),
        iconStyleData: IconStyleData(
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: isEnabled ? Colors.black54 : Colors.black26,
          ),
        ),
      ),
    );
  }
}

/// Displays animated login-related error messages.
///
/// This widget:
/// - Animates error visibility using [AnimatedSwitcher]
/// - Shows an alert icon with the error message
/// - Collapses when [error] is null
///
/// Typically placed below form fields.
class LoginErrorDisplay extends StatelessWidget {
  /// Message to show, or null to collapse the display.
  final String? error;

  const LoginErrorDisplay({
    super.key,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    // At least 40, what a one- or two-line message needs, but free to grow,
    // so a longer one pushes the button down instead of overflowing.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 40),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: error != null
            ? Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(HugeIcons.strokeRoundedAlertCircle,
                        color: Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        error!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}

/// A notice that sign-in is blocked, and why, such as for a database that has
/// expired.
///
/// Unlike [LoginErrorDisplay], which is one short line for a mistake the user
/// can fix by retyping, this holds a title and a message of several lines, for
/// a refusal that retrying will not change.
///
/// Typically placed above the sign-in button.
class LoginBlockedNotice extends StatelessWidget {
  /// Short heading of the notice.
  final String title;

  /// Longer explanation, which may run to several lines.
  final String message;

  const LoginBlockedNotice({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(HugeIcons.strokeRoundedAlertCircle,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// URL input field with protocol selector and history dropdown.
///
/// Features:
/// - Supports protocol selection (http / https)
/// - Displays previously used URLs in an overlay dropdown
/// - Shows a loading indicator while validating URL
/// - Displays error state using suffix icon
/// - Automatically hides history when exact match is typed
///
/// Useful for server/instance URL input during login.
class LoginUrlTextField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final IconData prefixIcon;
  final bool enabled;

  /// Form validator for the address; returns an error message or null.
  final String? Function(String?)? validator;
  final bool hasError;
  final ValueChanged<String>? onChanged;
  final AutovalidateMode? autovalidateMode;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Scheme currently chosen, `https://` or `http://`.
  final String selectedProtocol;

  /// Called when the scheme should change, including when a history entry is picked.
  final ValueChanged<String>? onProtocolChanged;

  /// Previously used addresses offered in the dropdown; the dropdown is not shown when empty.
  final List<String> urlHistory;

  /// Whether the address is being checked, which shows a progress indicator.
  final bool isLoading;

  /// Called with the full address of the history entry the user picked.
  final ValueChanged<String>? onHistorySelected;

  const LoginUrlTextField({
    super.key,
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.enabled = true,
    this.validator,
    this.hasError = false,
    this.onChanged,
    this.autovalidateMode,
    this.focusNode,
    this.autofocus = false,
    this.selectedProtocol = 'https://',
    this.onProtocolChanged,
    this.urlHistory = const [],
    this.isLoading = false,
    this.onHistorySelected,
  });

  @override
  State<LoginUrlTextField> createState() => _LoginUrlTextFieldState();
}

/// Internal state for [LoginUrlTextField].
///
/// Handles:
/// - Focus tracking
/// - Overlay dropdown creation/removal
/// - URL normalization and matching
/// - Dropdown positioning using [CompositedTransformFollower]
class _LoginUrlTextFieldState extends State<LoginUrlTextField> {
  /// Focus node of the text field; the widget's own node unless one was passed in.
  late FocusNode _focusNode;

  /// Entry in the overlay that draws the history dropdown, or null while it is hidden.
  OverlayEntry? _overlayEntry;

  /// Timer that hides the dropdown shortly after the user stops typing.
  Timer? _autoHideTimer;

  /// Anchors the dropdown to the text field so it follows the field when the page scrolls.
  final LayerLink _layerLink = LayerLink();

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _autoHideTimer?.cancel();
    if (_overlayEntry != null) {
      _overlayEntry!.remove();
      _overlayEntry = null;
    }

    if (widget.focusNode == null) {
      _focusNode.dispose();
    } else {
      _focusNode.removeListener(_onFocusChange);
    }
    super.dispose();
  }

  /// Reduces [url] to a comparable form: scheme removed, trimmed and lower-cased.
  String _normalizeUrl(String url) {
    return url.replaceFirst(RegExp(r'^https?://'), '').trim().toLowerCase();
  }

  /// Whether [input] equals an entry of [LoginUrlTextField.urlHistory], ignoring scheme and case.
  bool _isExactHistoryMatch(String input) {
    final normalizedInput = _normalizeUrl(input);

    return widget.urlHistory.any((historyUrl) {
      return _normalizeUrl(historyUrl) == normalizedInput;
    });
  }

  /// Shows the history dropdown when the field gains focus and there is history to offer, and hides it otherwise.
  void _onFocusChange() {
    if (_focusNode.hasFocus && widget.urlHistory.isNotEmpty && widget.enabled) {
      _showHistoryDropdown();
    } else {
      _hideDropdown();
    }
  }

  /// Shows the history dropdown below the field.
  ///
  /// When the field already holds text, schedules the dropdown to hide itself after
  /// a pause. Does nothing if it is already visible.
  void _showHistoryDropdown() {
    if (widget.controller.text.trim().isNotEmpty) {
      _scheduleAutoHide();
    } else {
      _autoHideTimer?.cancel();
    }

    if (_overlayEntry != null) return;

    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
  }

  /// Removes the history dropdown if it is showing and cancels the pending hide.
  void _hideDropdown() {
    _autoHideTimer?.cancel();
    if (_overlayEntry != null) {
      _overlayEntry!.remove();
      _overlayEntry = null;
    }
  }

  /// Hides the suggestions dropdown shortly after the user pauses typing,
  /// so it doesn't linger over the rest of the form once the address looks
  /// complete. Typing again re-shows it (via onChanged) and resets this timer.
  void _scheduleAutoHide() {
    _autoHideTimer?.cancel();
    _autoHideTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        _hideDropdown();
      }
    });
  }

  /// Builds the overlay entry that lists [LoginUrlTextField.urlHistory] under the field.
  ///
  /// The list is as wide as the field and at most 200 logical pixels tall. Tapping
  /// an entry calls [_selectUrl].
  OverlayEntry _createOverlayEntry() {
    RenderBox renderBox = context.findRenderObject() as RenderBox;
    var size = renderBox.size;

    return OverlayEntry(
      builder: (context) => Positioned(
        width: size.width,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: Offset(0.0, size.height + 4),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            color: Colors.white,
            child: Container(
              constraints: const BoxConstraints(
                maxHeight: 200,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.1),
                  width: 1,
                ),
              ),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: widget.urlHistory.length,
                itemBuilder: (context, index) {
                  final url = widget.urlHistory[index];
                  String displayUrl = url;

                  return InkWell(
                    onTap: () {
                      _selectUrl(url);
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              displayUrl,
                              style: GoogleFonts.manrope(
                                fontSize: 14,
                                fontWeight: FontWeight.w400,
                                color: Colors.black87,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Fills the field with [selectedUrl] after the user taps a history entry.
  ///
  /// Hides the dropdown, reports `https://` through [LoginUrlTextField.onProtocolChanged],
  /// then calls [LoginUrlTextField.onChanged] and [LoginUrlTextField.onHistorySelected].
  /// Unfocuses the field a moment later.
  void _selectUrl(String selectedUrl) {
    String protocol = 'https://';
    String cleanUrl = selectedUrl;
    _hideDropdown();
    widget.onProtocolChanged?.call(protocol);
    widget.controller.text = selectedUrl;
    widget.onChanged?.call(cleanUrl);
    widget.onHistorySelected?.call(selectedUrl);
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        _focusNode.unfocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CompositedTransformTarget(
          link: _layerLink,
          child: TextFormField(
            cursorColor: Colors.black,
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              color: Colors.black,
            ),
            controller: widget.controller,
            focusNode: _focusNode,
            autofocus: widget.autofocus,
            enabled: widget.enabled,
            validator: widget.validator,
            autovalidateMode: widget.autovalidateMode,
            onChanged: (value) {
              widget.onChanged?.call(value);

              if (_isExactHistoryMatch(value)) {
                _hideDropdown();
              } else if (_focusNode.hasFocus &&
                  widget.urlHistory.isNotEmpty &&
                  widget.enabled) {
                _showHistoryDropdown();
              }
            },
            onFieldSubmitted: (_) => _hideDropdown(),
            decoration: InputDecoration(
              hintText: widget.hint,
              hintStyle: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.black.withValues(alpha: .4)),
              prefixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 12, right: 8),
                    child: Icon(
                      widget.prefixIcon,
                      size: 20,
                      color: widget.enabled ? Colors.black54 : Colors.black26,
                    ),
                  ),
                  Container(
                    height: 48,
                    width: 72,
                    decoration: BoxDecoration(
                      border: Border(
                        right: BorderSide(
                          color: Colors.black.withValues(alpha: 0.2),
                          width: 1,
                        ),
                      ),
                    ),
                    child: PopupMenuButton<String>(
                      enabled: widget.enabled,
                      initialValue: widget.selectedProtocol,
                      padding: EdgeInsets.zero,
                      color: Colors.white,
                      constraints: const BoxConstraints(
                        minWidth: 72,
                        maxWidth: 72,
                      ),
                      itemBuilder: (context) => ['http://', 'https://']
                          .map((p) => PopupMenuItem<String>(
                                value: p,
                                child: Text(
                                  p,
                                  style: GoogleFonts.manrope(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black,
                                  ),
                                ),
                              ))
                          .toList(),
                      onSelected: (value) =>
                          widget.onProtocolChanged?.call(value),
                      child: Container(
                        height: 48,
                        width: 85,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                widget.selectedProtocol,
                                style: GoogleFonts.manrope(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: widget.enabled
                                      ? Colors.black
                                      : Colors.black26,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down,
                              size: 14,
                              color: widget.enabled
                                  ? Colors.black54
                                  : Colors.black26,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.isLoading)
                    Padding(
                      padding: const EdgeInsets.only(right: 20),
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.black54),
                        ),
                      ),
                    )
                  else if (widget.hasError && !widget.isLoading)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 20,
                      ),
                    ),
                ],
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.only(
                left: 0,
                right: 20,
                top: 16,
                bottom: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Primary action button for authentication screens.
///
/// This button:
/// - Supports loading state
/// - Disables itself when loading or [onPressed] is null
/// - Allows injecting a custom [loadingWidget]
/// - Matches the login UI theme
///
/// Commonly used for Login / Continue / Verify actions.
class LoginButton extends StatelessWidget {
  /// Label shown on the button.
  final String text;

  /// Called when the button is tapped; the button is disabled when null.
  final VoidCallback? onPressed;

  /// Whether an action is running, which disables the button and may swap the label for [loadingWidget].
  final bool isLoading;

  /// Shown instead of [text] while [isLoading] is true; the label stays when null.
  final Widget? loadingWidget;

  /// Whether the button may be used; false dims and disables it.
  final bool isEnabled;

  const LoginButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.loadingWidget,
    this.isEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final bool isInteractive = isEnabled && !isLoading && onPressed != null;

    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: isInteractive ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor:
              isInteractive ? Colors.black : Colors.black.withValues(alpha: 0.3),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.black.withValues(alpha: 0.2),
          disabledForegroundColor: Colors.white,
          overlayColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: isLoading && loadingWidget != null
            ? loadingWidget!
            : Text(
                text,
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}
