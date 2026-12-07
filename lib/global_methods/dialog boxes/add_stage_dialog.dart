import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobo_crm/global_methods/widgets/forms/field_label.dart';
import 'package:mobo_crm/screens/opportunity/providers/opportunity_data_provider.dart';
import 'package:mobo_crm/utils/snackbar.dart';
import 'package:provider/provider.dart';

import '../../Rating/review_service.dart';
import '../../utils/app_theme.dart';

/// A modal dialog that allows the user to create a new CRM stage (pipeline stage)
/// in the Odoo `crm.stage` model.
///
/// Features:
/// - Simple input for stage name
/// - Loading state handling with disabled UI + spinner
/// - Success/error feedback via custom snackbars
/// - Automatic refresh of opportunity list after successful creation
/// - Informative hint explaining where the new stage will appear
///
/// The new stage is typically inserted **before** the "Add Stage" button
/// (implementation detail handled in backend/provider).
class AddStageDialog extends StatefulWidget {
  const AddStageDialog({super.key});

  @override
  State<AddStageDialog> createState() => _AddStageDialogState();
}

/// State for [AddStageDialog]: holds the stage name input and the in-flight flag while the stage is created.
class _AddStageDialogState extends State<AddStageDialog> {
  /// Controller for the stage name field.
  final TextEditingController _stageNameController = TextEditingController();
  /// Whether the create request is in flight; disables the button and shows its spinner.
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _stageNameController.addListener(_onTextChanged);
  }

  /// Rebuilds the dialog so the Create button follows whether the name field is empty.
  void _onTextChanged() {
    setState(() {});
  }

  @override
  void dispose() {
    _stageNameController.removeListener(_onTextChanged);
    _stageNameController.dispose();
    super.dispose();
  }

  /// Validates input and creates a new CRM stage via the provider.
  ///
  /// Flow:
  /// 1. Checks for non-empty stage name (trimmed)
  /// 2. Sets loading state and disables UI
  /// 3. Calls `OpportunityDataProvider.createCrmStage`
  /// 4. On success:
  ///    - Shows success snackbar with stage name
  ///    - Refreshes the full opportunity list
  ///    - Closes dialog
  /// 5. On error: shows error snackbar
  /// 6. Always resets loading state (if widget still mounted)
  ///
  /// Any unhandled exceptions from the provider are caught and displayed.
  Future<void> _createStage() async {
    if (_stageNameController.text.trim().isEmpty) {
      CustomSnackbar.showError(context, 'Please enter a stage name');
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final opportunityProvider =
          Provider.of<OpportunityDataProvider>(context, listen: false);

      final success = await opportunityProvider.createCrmStage(
        context: context,
        stageName: _stageNameController.text.trim(),
      );

      if (success && mounted) {
        // Everything after the pop runs on the navigator's own context: this
        // dialog's is gone by then. The board picks the new stage up by
        // itself (createCrmStage refreshes the stages).
        final navigator = Navigator.of(context);
        if (!navigator.mounted) return;
        final navigatorContext = navigator.context;
        if (!navigatorContext.mounted) return;
        final stageName = _stageNameController.text.trim();
        navigator.pop();
        CustomSnackbar.showSuccess(
            navigatorContext, 'Stage "$stageName" created successfully!');
        await ReviewService().trackSignificantEvent();
        Future.delayed(const Duration(seconds: 3), () {
          if (navigatorContext.mounted) {
            ReviewService().checkAndShowRating(navigatorContext);
          }
        });
        if (navigatorContext.mounted) {
          await opportunityProvider.getOpportunities(
            context: navigatorContext,
            loading: true,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        CustomSnackbar.showError(context, 'Error creating stage: $e');
      }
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
    final canCreate =
        !_isLoading && _stageNameController.text.trim().isNotEmpty;

    return Dialog(
      backgroundColor: isDark ? AppTheme.darkSurface : Colors.white,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add New Stage',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.valueColor(isDark),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _isLoading ? null : () => Navigator.of(context).pop(),
                    icon: Icon(
                      HugeIcons.strokeRoundedCancel01,
                      size: 20,
                      color: AppTheme.valueColor(isDark),
                    ),
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade200,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Stage Name', isRequired: true),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _stageNameController,
                    enabled: !_isLoading,
                    autofocus: true,
                    cursorColor: AppTheme.primaryColor,
                    decoration: AppTheme.fieldDecoration(
                      isDark,
                      hintText: 'Enter stage name (e.g., "Qualified")',
                    ),
                    style: AppTheme.fieldValueStyle(isDark),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[850] : const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue[600],
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'The new stage will be added right before the "Add Stage" button.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.blue[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: canCreate ? _createStage : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        // Saving keeps the brand colour behind the spinner;
                        // only an empty name greys the button out.
                        disabledBackgroundColor: _isLoading
                            ? AppTheme.primaryColor
                            : AppTheme.disabledButtonFillFor(isDark),
                        disabledForegroundColor: AppTheme.disabledButtonText,
                        elevation: 0,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Create Stage',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
