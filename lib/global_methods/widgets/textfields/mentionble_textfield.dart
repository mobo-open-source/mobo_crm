import 'package:flutter/material.dart';
import 'package:mention_tag_text_field/mention_tag_text_field.dart';
import 'package:mobo_crm/global_methods/const.dart';
import 'package:mobo_crm/models/models.dart';
import 'package:odoo_rpc/odoo_rpc.dart';

import '../../../core/company/session/company_session_manager.dart';

/// A multiline text field with @mention support that fetches and displays
/// customer suggestions from Odoo (`res.partner`) in real-time.
///
/// Features:
///   - Triggers suggestions when user types `@` followed by text
///   - Fetches matching customers via `search_read` (name ilike query)
///   - Displays results in a positioned overlay below the field
///   - Supports custom mention styling via `MyCustomTag`
///   - Calls `onMentionTapped` with updated mentions list and full text
///   - Calls `onTextChanged` on every text change
///   - Dismisses overlay on outside tap or selection
///
/// Dependencies:
///   - `mention_tag_text_field` package for mention parsing & rendering
///   - `OdooClient` from `odoo_rpc` for backend queries
class MentionTagTextFieldExample extends StatefulWidget {
  /// Odoo client; accepted for API compatibility, the suggestion query itself goes through `CompanySessionManager`.
  final OdooClient client;

  /// Placeholder shown while the field is empty.
  final String hintText;

  /// Called on every edit with the current mentions and the composed text.
  final void Function(dynamic value, String text)? onTextChanged;

  /// Called after a suggestion is picked, with the updated mentions and the composed text; must be non-null for suggestions to be selectable.
  final void Function(dynamic value, String text)? onMentionTapped;

  /// Widget at the start of the field.
  final Widget? prefixIcon;

  /// Widget at the end of the field, e.g. a send button.
  final Widget? suffixIcon;

  /// Lets the caller own the controller, so it can read the composed text and
  /// its mentions directly instead of keeping a mirror in sync, and clear the
  /// field once the text has been sent. A controller is created internally
  /// (and disposed) when this is left null.
  final MentionTagTextEditingController? controller;

  /// Turns the keyboard's return key into a send action and reports the text
  /// when it is pressed. Without it the field stays multiline and the return
  /// key inserts a newline.
  final void Function(String text)? onSubmitted;

  const MentionTagTextFieldExample({
    super.key,
    required this.client,
    required this.hintText,
    this.onMentionTapped,
    this.onTextChanged,
    this.prefixIcon,
    this.suffixIcon,
    this.controller,
    this.onSubmitted,
  });

  @override
  State<MentionTagTextFieldExample> createState() =>
      _MentionTagTextFieldExampleState();
}

/// State for [MentionTagTextFieldExample]: owns the controller, the suggestion overlay and the search results.
class _MentionTagTextFieldExampleState
    extends State<MentionTagTextFieldExample> {
  /// Controller holding the text and mentions: the caller's [MentionTagTextFieldExample.controller] or an internally created one.
  late final MentionTagTextEditingController _controller =
      widget.controller ?? MentionTagTextEditingController();

  /// Only a controller this state created may be disposed here.
  bool get _ownsController => widget.controller == null;

  /// Key used to find the field's position when placing the suggestion overlay.
  final GlobalKey _textFieldKey = GlobalKey();

  /// Overlay showing the customer suggestions, or null when closed.
  OverlayEntry? _overlayEntry;

  /// Mention text currently being typed (starting with `@`), or null when no mention is in progress.
  String? mentionValue;

  /// Customers returned by the latest `@` search.
  List<CustomerItem> searchResults = [];

  @override
  void initState() {
    super.initState();
    if (_ownsController) _controller.setText = "";
  }

  @override
  void dispose() {
    _removeOverlay();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        mentionField(),
      ],
    );
  }

  /// Builds the mention-enabled text field inside a rounded, lightly shadowed card.
  Widget mentionField() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: 0.04),
            offset: const Offset(0, 1),
            blurRadius: 3,
            spreadRadius: 0,
          ),
        ],
      ),
      child: MentionTagTextField(
        key: _textFieldKey,
        // A multiline keyboard gives the return key a newline, so the send
        // action is only requested when the caller wants to act on it.
        keyboardType: widget.onSubmitted == null
            ? TextInputType.multiline
            : TextInputType.text,
        textInputAction:
            widget.onSubmitted == null ? null : TextInputAction.send,
        onSubmitted: widget.onSubmitted == null
            ? null
            : (_) => widget.onSubmitted!(_controller.getText),
        minLines: 1,
        maxLines: 5,
        controller: _controller,
        onMention: (value) => onMention(value),
        onChanged: (value) {
          if (widget.onTextChanged != null) {
            widget.onTextChanged!(_controller.mentions, _controller.getText);
          }
        },
        mentionTagDecoration: MentionTagDecoration(
          mentionStart: ['@', '#'],
          mentionBreak: ' ',
          allowDecrement: false,
          allowEmbedding: false,
          showMentionStartSymbol: false,
          maxWords: null,
          mentionTextStyle: const TextStyle(
            color: Colors.blue,
          ),
        ),
        decoration: InputDecoration(
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          filled: true,
          fillColor: isDark ? Colors.grey[850] : Colors.white,
          border: InputBorder.none,
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: Theme.of(context).primaryColor,
              width: 1.5,
            ),
          ),
          hintText: widget.hintText,
          prefixIcon: widget.prefixIcon,
          suffixIcon: widget.suffixIcon,
          hintStyle: TextStyle(
            color: isDark
                ? Colors.white70
                : const Color(0xff1E1E1E).withValues(alpha: 0.7),
            fontWeight: FontWeight.w400,
            fontSize: 15,
            height: 1.0,
          ),
        ),
      ),
    );
  }

  /// Shows the suggestion overlay below (or above) the text field, replacing any open one.
  void _showOverlay() {
    _removeOverlay();
    _overlayEntry = _createOverlayEntry();
    Overlay.of(context).insert(_overlayEntry!);
  }

  /// Creates the positioned overlay entry listing [searchResults], placed above the field when there is little room below.
  OverlayEntry _createOverlayEntry() {
    final RenderBox? textFieldBox =
        _textFieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (textFieldBox == null) {
      return OverlayEntry(builder: (context) => const SizedBox.shrink());
    }

    final offset = textFieldBox.localToGlobal(Offset.zero);
    final screenHeight = MediaQuery.of(context).size.height;
    final textFieldTop = offset.dy;
    final textFieldBottom = offset.dy + textFieldBox.size.height;
    final spaceBelow = screenHeight - textFieldBottom;
    final halfScreen = screenHeight / 2;
    const dropdownHeight = 200.0;

    bool showAbove = spaceBelow < halfScreen && textFieldTop > dropdownHeight;

    double topPosition =
        showAbove ? textFieldTop - dropdownHeight - 5 : textFieldBottom + 15;

    return OverlayEntry(
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          _removeOverlay();
          mentionValue = null;
          searchResults.clear();
          setState(() {});
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: Container(color: Colors.transparent),
            ),
            Positioned(
              width: textFieldBox.size.width,
              left: offset.dx,
              top: topPosition,
              child: Card(
                elevation: 4.0,
                color: isDark ? const Color(0xFF1E1E1E) : AppColors().fillColor,
                child: SizedBox(
                  height: dropdownHeight,
                  width: textFieldBox.size.width,
                  child: searchResults.isEmpty
                      ? Center(
                          child: CircularProgressIndicator(
                          color: Theme.of(context).primaryColor,
                        ))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: searchResults.length,
                          itemBuilder: (context, index) {
                            final item = searchResults[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              child: Material(
                                color: Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                child: InkWell(
                                  onTap: () {
                                    final mentionIndex =
                                        _controller.mentions.length;
                                    _controller.addMention(
                                      label: item.name,
                                      data: item,
                                      stylingWidget: MyCustomTag(
                                        controller: _controller,
                                        text: item.name,
                                        index: mentionIndex,
                                      ),
                                    );
                                    widget.onMentionTapped!(
                                      _controller.mentions,
                                      _controller.getText,
                                    );
                                    mentionValue = null;
                                    searchResults.clear();
                                    _removeOverlay();
                                    setState(() {});
                                  },
                                  borderRadius: BorderRadius.circular(8),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                    child: Row(
                                      children: [
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              item.name,
                                              style:
                                                  const TextStyle(fontSize: 14),
                                            ),
                                            Text(
                                              item.email.isNotEmpty
                                                  ? item.email
                                                  : item.fullname,
                                              style: TextStyle(
                                                  color: Colors.grey.shade400,
                                                  fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      );
      },
    );
  }

  /// Removes the suggestion overlay if it is showing.
  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  /// Handles the mention text being typed: for an `@` mention it searches customers and shows the suggestions, otherwise it closes the overlay.
  Future<void> onMention(String? value) async {
    mentionValue = value;
    setState(() {});
    if (value == null || !value.startsWith('@')) {
      _removeOverlay();
      searchResults.clear();
      return;
    }

    final input = value.substring(1);
    searchResults = await fetchCustomers(input);
    if (searchResults.isNotEmpty && mentionValue != null) {
      _showOverlay();
    }

    setState(() {});
  }

  /// Searches `res.partner` for names containing [input] (at most 10) and returns them, or an empty list on error.
  Future<List<CustomerItem>> fetchCustomers(String input) async {
    try {
      final response = await CompanySessionManager.callKwWithCompany({
        'model': 'res.partner',
        'method': 'search_read',
        'args': [
          [
            ['name', 'ilike', '%$input']
          ]
        ],
        'kwargs': {
          'fields': ['name', 'complete_name', 'email'],
          'limit': 10,
        },
      });

      return (response as List)
          .map((json) => CustomerItem.fromJson(json))
          .toList();
    } catch (e) {
      return [];
    }
  }
}

/// Blue text tag that renders a picked mention inside the text field.
class MyCustomTag extends StatelessWidget {
  const MyCustomTag({
    super.key,
    required this.controller,
    required this.text,
    required this.index,
  });

  /// Controller the mention belongs to.
  final MentionTagTextEditingController controller;

  /// Label of the mention (the partner name).
  final String text;

  /// Position of the mention within the controller's mention list.
  final int index;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: const TextStyle(
              color: Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
}
