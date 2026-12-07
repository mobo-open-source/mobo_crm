import 'package:custom_rating_bar/custom_rating_bar.dart';
import 'package:flutter/material.dart';

import 'package:mobo_crm/global_methods/widgets/drop_downs/custom_dropdown.dart';
import 'package:mobo_crm/global_methods/widgets/forms/field_label.dart';
import 'package:mobo_crm/global_methods/widgets/forms/mobo_submit_button.dart';
import 'package:mobo_crm/global_methods/widgets/textfields/custom_editing_fields.dart';
import 'package:mobo_crm/global_methods/widgets/transition/page_transition.dart';
import 'package:mobo_crm/initilisation.dart';
import 'package:mobo_crm/models/models.dart';
import 'package:mobo_crm/screens/lead/new_lead_form.dart';

import 'package:mobo_crm/screens/myActivities/activity/provider/activity_data_provider.dart';
import 'package:mobo_crm/screens/opportunity/providers/opportunity_data_provider.dart';
import 'package:mobo_crm/utils/snackbar.dart';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:provider/provider.dart';

import '../../Rating/review_service.dart';
import '../../core/company/session/company_session_manager.dart';
import '../../core/navigation/data_loss_warning_dialog.dart';

/// A modal dialog for quickly creating a new CRM Opportunity (or sometimes Lead)
/// directly in a specific pipeline stage.
///
/// Main purpose:
///   - Create a new `crm.lead` record of type 'opportunity'
///   - Assign it to the provided `stageId`
///   - Link to an existing customer/partner
///   - Set basic fields: name, expected revenue, priority, email/phone, description
///
/// Features two main actions:
///   - "Add" → creates & refreshes pipeline
///   - "Edit" → creates then immediately opens in edit form (`NewLeadForm`)
class OpportunityLeadDialog extends StatefulWidget {
  final int stageId;

  /// Label to differentiate usage context ('opportunity' or 'lead')
  /// Currently affects navigation behavior after "Edit" button
  final String label;

  const OpportunityLeadDialog(
      {super.key, required this.stageId, this.label = "opportunity"});

  @override
  State<OpportunityLeadDialog> createState() => _OpportunityLeadDialogState();
}

/// State for [OpportunityLeadDialog]: holds the form inputs and builds the `crm.lead` values on save.
class _OpportunityLeadDialogState extends State<OpportunityLeadDialog> {
  /// Text of the customer search field; it must be non-empty before the Add button is enabled.
  final TextEditingController customerNamecontroller = TextEditingController();
  /// Text of the opportunity name field.
  final TextEditingController opportunityNameController =
      TextEditingController();
  /// Text of the customer phone field.
  final TextEditingController phoneController = TextEditingController();
  /// Text of the expected revenue field, parsed to a double on save (`expected_revenue`).
  final TextEditingController expectedRevenueController =
      TextEditingController();
  /// Text of the internal notes field, saved as the lead `description`.
  final TextEditingController internalNotesController = TextEditingController();
  /// Key of the form that wraps the dialog's fields.
  final _formKey = GlobalKey<FormState>();

  /// `res.partner` id of the chosen customer, or null before one is picked.
  int? selectedCustomerId;

  /// Star rating from 0 to 3 chosen by the user, saved as the lead `priority`.
  double priority = 0;
  /// Priority labels; not read elsewhere in this class (the star rating is used instead).
  final List<String> priorityList = ["Low", "Medium", "High"];
  /// Selected entry of [priorityList]; not read elsewhere in this class.
  String? selectedPriority;
  /// Whether name, customer and expected revenue are all filled, which enables the Add button.
  bool _hasRequiredData = false;

  /// True from the tap until the opportunity is created or refused. The
  /// button follows this, not the pipeline's own loading flag: that one is
  /// also set by unrelated board reloads, which left the button stuck on
  /// "Adding...", and it is not set during the create call itself, which let
  /// a second tap create a duplicate.
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    opportunityNameController.addListener(_checkRequiredData);
    customerNamecontroller.addListener(_checkRequiredData);
    expectedRevenueController.addListener(_checkRequiredData);
  }

  /// Recomputes [_hasRequiredData] from the name, customer and revenue fields and rebuilds only when it changes.
  void _checkRequiredData() {
    final hasData = opportunityNameController.text.trim().isNotEmpty &&
        customerNamecontroller.text.trim().isNotEmpty &&
        expectedRevenueController.text.trim().isNotEmpty;
    if (hasData != _hasRequiredData) {
      setState(() {
        _hasRequiredData = hasData;
      });
    }
  }

  /// Whether any field has been filled in, used to decide if closing needs a discard confirmation.
  bool _hasChanges() {
    return opportunityNameController.text.trim().isNotEmpty ||
        customerNamecontroller.text.trim().isNotEmpty ||
        phoneController.text.trim().isNotEmpty ||
        expectedRevenueController.text.trim().isNotEmpty ||
        internalNotesController.text.trim().isNotEmpty;
  }

  /// Closes the dialog, first asking for confirmation through [DataLossWarningDialog] when there are unsaved changes.
  Future<void> _handleClose() async {
    if (!_hasChanges()) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final result = await DataLossWarningDialog.show(
      context: context,
      title: 'Discard Changes?',
      message: 'You have unsaved changes. Do you want to discard them?',
      confirmText: 'Discard',
      cancelText: 'Keep Editing',
    );
    if ((result ?? false) && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    opportunityNameController.removeListener(_checkRequiredData);
    customerNamecontroller.removeListener(_checkRequiredData);
    expectedRevenueController.removeListener(_checkRequiredData);
    opportunityNameController.dispose();
    phoneController.dispose();
    expectedRevenueController.dispose();
    customerNamecontroller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final odoomanagerprovider =
        Provider.of<OdooClientManager>(context, listen: false);
    final allcustomer = odoomanagerprovider.customerItems;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  Text(
                    "Add Pipeline",
                    style: TextStyle(
                        color: isDark ? Colors.white : Colors.black,
                        fontSize: 18,
                        fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _handleClose,
                    icon:
                        const Icon(Icons.close, color: Colors.grey, size: 24),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  )
                ],
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.grey[700] : Colors.grey[200],
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const FieldLabel("Contact", isRequired: true),
                      const SizedBox(height: 10),
                      SearchableDropdown<CustomerItem>(
                        items: allcustomer,
                        displayText: (item) => item.name,
                        onItemSelected: (selectedItem) {
                          setState(() {
                            selectedCustomerId = selectedItem.id;
                          });
                        },
                        controller: customerNamecontroller,
                        hintText: "Search Contact",
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Contact is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 10),

                      CustomEditingFields(
                        isRequired: true,
                        bottomPadding: 10,
                        controller: opportunityNameController,
                        isEditable: true,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return "This field can't be empty";
                          }
                          return null;
                        },
                        title: "Opportunity Name",
                        hintText: "Enter opportunity name",
                      ),

                      CustomEditingFields(
                        bottomPadding: 10,
                        controller: phoneController,
                        inputType: TextInputType.number,
                        isEditable: true,
                        validator: (value) {
                          return null;
                        },
                        title: "Phone",
                        hintText: "Phone",
                      ),

                      CustomEditingFields(
                        isRequired: true,
                        bottomPadding: 10,
                        controller: expectedRevenueController,
                        isEditable: true,
                        inputType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Expected revenue is required';
                          }
                          if (!RegExp(r'^\d+$').hasMatch(value)) {
                            return 'Please enter digits only';
                          }
                          return null;
                        },
                        title: "Expected Revenue",
                        hintText: "Expected Revenue",
                      ),

                      CustomEditingFields(
                        bottomPadding: 10,
                        controller: internalNotesController,
                        isEditable: true,
                        isExpanable: true,
                        validator: (value) {
                          return null;
                        },
                        title: "Description",
                        hintText: "Description",
                      ),

                      Row(
                        children: [
                          const FieldLabel("Priority"),
                          const SizedBox(width: 8),
                          RatingBar(
                            size: 20,
                            filledIcon: Icons.star_rounded,
                            emptyColor: Colors.grey[400]!,
                            emptyIcon: Icons.star_outline_rounded,
                            onRatingChanged: (value) {
                              setState(() {
                                priority = value;
                              });
                            },
                            initialRating: 0,
                            maxRating: 3,
                          )
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Outside the scrolling form, so it stays in view however far
            // the fields are scrolled.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Consumer3<OdooClientManager, OpportunityDataProvider,
                      ActivityDataProvider>(
                  builder: (context, provider, opportunityprovider,
                      activitydataprovider, child) {
                return MoboSubmitButton(
                  label: "Add Pipeline",
                  loadingLabel: "Adding...",
                  isLoading: _isSaving,
                  isReady: _hasRequiredData,
                  onPressed: _hasRequiredData && !_isSaving
                      ? () => _submit(provider, opportunityprovider)
                      : null,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  /// Validates, creates the opportunity and refreshes the pipeline, which
  /// closes the dialog.
  Future<void> _submit(
    OdooClientManager clientManager,
    OpportunityDataProvider opportunityProvider,
  ) async {
    if (!_formKey.currentState!.validate()) return;

    final route = ModalRoute.of(context);
    setState(() => _isSaving = true);
    final success = await _saveOpportunity(clientManager.client!, context, false);
    if (!success) {
      if (mounted) setState(() => _isSaving = false);
      return;
    }

    if (mounted) {
      await opportunityProvider.getOpportunities(
        isPop: true,
        customFilter: opportunityProvider.lastFilter,
        loading: true,
        context: context,
        isOpportunity: true,
        isLead: false,
      );
    }
    // The refresh closes the dialog only when it succeeds. The opportunity
    // exists either way, so close it if it is still showing.
    if (mounted && (route?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }

    await ReviewService().trackSignificantEvent();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        await ReviewService().checkAndShowRating(context);
      }
    });
  }

  /// Creates a new `crm.lead` record of type 'opportunity' in Odoo.
  ///
  /// Parameters:
  ///   - [client]        Authenticated Odoo RPC client
  ///   - [context]       BuildContext for mounted checks & snackbars
  ///   - [openEditAfterCreate]  If true, navigates to edit form after creation
  ///
  /// Returns `true` on success, `false` on failure (shows error snackbar).
  ///
  /// Important fields mapped:
  ///   - name → opportunity name
  ///   - partner_id → selected customer
  ///   - stage_id → provided stage
  ///   - expected_revenue → numeric string
  ///   - priority → 0..2 (from 0–3 star rating)
  ///   - description → internal notes
  Future<bool> _saveOpportunity(
      OdooClient client, BuildContext context, bool isEdit) async {
    final newOpportunity = {
      "name": opportunityNameController.text,
      "partner_id": selectedCustomerId,
      "type": "opportunity",
      'stage_id': widget.stageId,
      "expected_revenue":
          double.tryParse(expectedRevenueController.text) ?? 0.0,
      "description": internalNotesController.text,
      // Odoo's priorities run 0 (none) to 3 (very high), one per star.
      'priority': priority.toInt().clamp(0, 3).toString(),
    };

    try {
      final opportunityId = await CompanySessionManager.callKwWithCompany({
        'model': 'crm.lead',
        'method': 'create',
        'args': [newOpportunity],
        'kwargs': {},
      });

      // Odoo returns the new record's id on success. Anything else (null,
      // an error payload, etc.) means nothing was actually persisted, even
      // though no exception was thrown.
      if (opportunityId is! int) {
        throw Exception('Unexpected response from server: $opportunityId');
      }

      if (isEdit) {
        if (context.mounted) {
          Navigator.pushReplacement(
              context,
              SlidingPageTransitionRL(
                  page: NewLeadForm(
                      lead: {'id': opportunityId, 'type': 'opportunity'})));
        }
      }

      return true;
    } catch (e) {
      // Leave the dialog open on failure so the entered data isn't lost and
      // the user doesn't mistake the dialog closing for a successful save.
      if (context.mounted) {
        final detail = e is OdooException ? e.message : e.toString();
        CustomSnackbar.showError(context, 'Error creating opportunity: $detail');
      }

      return false;
    }
  }
}
