import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../../../utils/app_theme.dart';
import '../../../utils/snackbar.dart';
import '../forms/field_label.dart';

/// The kind of quick action a field can trigger (call, email, open website, or map).
enum FieldActionType { phone, email, website, location }

/// A labelled, editable text field with an optional prefix/suffix and a quick
/// action (call, email, open website, or map) selected via [FieldActionType].
class CustomEditingFields extends StatefulWidget {
  final String title;

  /// Latitude used by the `location` action to open the map.
  final double? lat;

  /// Longitude used by the `location` action to open the map.
  final double? long;

  /// Controller holding the field's text.
  final TextEditingController controller;

  /// Whether the text can be edited; when false the field is read-only.
  final bool isEditable;

  /// Form validator; its message is also shown in the red error row under the field.
  final String? Function(String?)? validator;

  /// Placeholder shown while the field is empty.
  final String hintText;

  /// Keyboard type, ignored in favour of multiline when [isExpanable] is true.
  final TextInputType inputType;

  /// Whether to omit the title label and bottom spacing and render just the input.
  final bool textfieldOnly;

  /// Whether to show [prefixicon] at the start of the field.
  final bool isPrefix;

  /// Called with the new text on every edit.
  final void Function(String)? onChanged;

  /// Icon at the start of the field when [isPrefix] is true.
  final Widget? prefixicon;

  /// Whether to show [suffixicon] at the end of the field (an action icon takes precedence).
  final bool isSuffix;

  /// Icon at the end of the field when [isSuffix] is true and no [actionType] is set.
  final Widget? suffixicon;

  /// Space below the field in logical pixels.
  final double bottomPadding;

  /// Accepted but not read by the current layout.
  final bool isBold;

  /// When true, tapping the field does not show the [message] warning.
  final bool dontShow;

  /// Whether the field grows over several lines (multiline keyboard).
  final bool isExpanable;

  /// Warning shown on tap when [showMessage] is true and [dontShow] is false.
  final String message;

  /// Whether tapping the field shows [message], typically while the form is not in edit mode.
  final bool showMessage;

  /// Quick action offered as a button at the end of the field; null shows none.
  final FieldActionType? actionType;

  /// Whether to append the red required marker to the title.
  final bool isRequired;

  /// Called when the field is tapped, after the optional warning.
  final VoidCallback? onTap;

  /// When [validator] runs on its own; by default only when the enclosing
  /// `Form` is validated.
  final AutovalidateMode? autovalidateMode;

  const CustomEditingFields({
    super.key,
    this.lat = 0,
    this.long = 0,
    this.isExpanable = false,
    this.onChanged,
    this.dontShow = false,
    this.validator,
    required this.title,
    this.bottomPadding = 20,
    required this.controller,
    required this.hintText,
    this.prefixicon,
    this.showMessage = false,
    this.message = 'Please enable edit mode',
    this.actionType,
    required this.isEditable,
    this.textfieldOnly = false,
    this.isPrefix = false,
    this.isSuffix = false,
    this.isBold = false,
    this.suffixicon,
    this.isRequired = false,
    this.onTap,
    this.autovalidateMode,
    this.inputType = TextInputType.name,
  });

  @override
  State<CustomEditingFields> createState() => _CustomEditingFieldsState();
}

/// State for [CustomEditingFields]: tracks the validator's latest error for the custom error row.
class _CustomEditingFieldsState extends State<CustomEditingFields> {
  /// Latest validation error, shown under the field; null when valid.
  String? _errorText;

  /// Performs the quick action for [CustomEditingFields.actionType] on the current text: dial, compose an email with a template subject and body, open the website (adding `https://` if needed) or open the map at [CustomEditingFields.lat] and [CustomEditingFields.long].
  ///
  /// Shows an error snackbar when the field is empty or the coordinates are missing.
  void _handleAction(BuildContext context) async {
    final value = widget.controller.text.trim();
    if (value.isEmpty) {
      CustomSnackbar.showError(context, 'Field is empty');
      return;
    }
    switch (widget.actionType) {
      case FieldActionType.phone:
        await launchUrlString('tel:$value');
        break;
      case FieldActionType.email:
        final emailUrl = Uri(
          scheme: 'mailto',
          path: value,
          query: Uri.encodeFull(
              'subject=Following Up on Our Last Conversation&body=Hi,\n\nI hope you\'re doing well. I just wanted to follow up regarding our recent discussion. Please let me know if you have any questions or need further assistance.\n\nLooking forward to your response.\n\nBest regards,\n[Your Name]'),
        ).toString();
        await launchUrlString(emailUrl);
        break;
      case FieldActionType.website:
        final websiteUrl =
            value.startsWith("http") ? value : "https://$value";
        await launchUrlString(websiteUrl);
        break;
      case FieldActionType.location:
        if (widget.lat != null &&
            widget.long != null &&
            widget.lat != 0 &&
            widget.long != 0) {
          await launchUrlString(
              'https://www.google.com/maps/search/?api=1&query=${widget.lat},${widget.long}');
        } else {
          CustomSnackbar.showError(context, 'Location coordinates not available.');
        }
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Icon? actionIcon;
    if (widget.actionType != null) {
      switch (widget.actionType!) {
        case FieldActionType.phone:
          actionIcon = Icon(HugeIcons.strokeRoundedCall,
              color: Theme.of(context).primaryColor);
          break;
        case FieldActionType.email:
          actionIcon = Icon(HugeIcons.strokeRoundedMail02,
              color: Theme.of(context).primaryColor);
          break;
        case FieldActionType.website:
          actionIcon = Icon(HugeIcons.strokeRoundedGlobe02,
              color: Theme.of(context).primaryColor);
          break;
        case FieldActionType.location:
          actionIcon = Icon(HugeIcons.strokeRoundedLocation05,
              color: Theme.of(context).primaryColor);
          break;
      }
    }

    final Widget? suffix = widget.actionType != null
        ? IconButton(
            icon: actionIcon!,
            onPressed: () => _handleAction(context),
          )
        : (widget.isSuffix ? widget.suffixicon : null);

    final inputDecoration = AppTheme.fieldDecoration(
      isDark,
      hintText: widget.hintText,
      prefixIcon: widget.isPrefix ? widget.prefixicon : null,
      suffixIcon: suffix,
      hasError: _errorText != null,
    );

    final textField = TextFormField(
      cursorColor: AppTheme.primaryColor,
      onTap: () {
        if (!widget.dontShow && widget.showMessage) {
          CustomSnackbar.showWarning(context, widget.message);
        }
        widget.onTap?.call();
      },
      onChanged: widget.onChanged,
      // Unfocus the field itself, not the page's FocusScope: unfocusing the
      // scope leaves this field as the page's remembered focus, so closing
      // any dropdown, date picker or dialog put the cursor back in it.
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      readOnly: !widget.isEditable,
      keyboardType:
          widget.isExpanable ? TextInputType.multiline : widget.inputType,
      minLines: widget.isExpanable ? 1 : null,
      maxLines: widget.isExpanable ? null : 1,
      controller: widget.controller,
      style: AppTheme.fieldValueStyle(isDark),
      decoration: inputDecoration,
      autovalidateMode: widget.autovalidateMode,
      validator: (value) {
        final error = widget.validator?.call(value);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _errorText != error) {
            setState(() => _errorText = error);
          }
        });
        return error;
      },
    );

    final errorRow = _errorText != null
        ? Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(
              _errorText!,
              style: const TextStyle(color: Colors.red, fontSize: 12),
            ),
          )
        : null;

    if (widget.textfieldOnly && !widget.isExpanable) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          textField,
          if (errorRow != null) errorRow,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(widget.title, isRequired: widget.isRequired),
        const SizedBox(height: 10),
        textField,
        if (errorRow != null) errorRow,
        SizedBox(height: widget.bottomPadding),
      ],
    );
  }
}
