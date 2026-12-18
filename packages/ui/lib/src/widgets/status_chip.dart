import 'package:easyfleet_core/easyfleet_core.dart';
import 'package:flutter/material.dart';

import 'app_scaffold.dart';

/// Colored status pill used across both apps.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.dense = false});

  final String status;
  final bool dense;

  static const _verified = AppColors.verified;
  static const _signal = AppColors.signal;
  static const _ink = AppColors.inkSoft;
  static const _danger = AppColors.danger;

  /// Accessible foregrounds: the bright brand hues remain tints, bars and
  /// icons, while status text uses the darker/lighter counterpart.
  static const _signalText = AppColors.signalInk;
  static const _signalTextOnInk = AppColors.signalOnInk;
  static const _verifiedText = AppColors.verifiedInk;
  static const _dangerText = AppColors.dangerInk;

  static const _colors = <String, Color>{
    // Verification / approval
    'VERIFIED': _verified,
    'APPROVED': _verified,
    'ACTIVE': _verified,
    'COMPLETED': _verified,
    'AVAILABLE': _verified,
    'PENDING': _signal,
    'SUBMITTED': _signal,
    'APPLIED': _signal,
    'TRIAL': _signal,
    'ASSIGNED': AppColors.slate,
    'IN_TRANSIT': AppColors.slate,
    'SHORTLISTED': AppColors.slate,
    'ON_TRIP': AppColors.slate,
    'OPEN': AppColors.slate,
    'PLANNED': _ink,
    'NOT_SUBMITTED': _ink,
    'UNBOUND': _ink,
    'FAILED': _danger,
    'REJECTED': _danger,
    'EXPIRED': _danger,
    'CANCELLED': _danger,
    'FAULTY': _danger,
    'REVIEW_REQUIRED': _signal,
    'CLOSURE_PENDING': _signal,
    'IN_MAINTENANCE': _signal,
    'OFFLINE': AppColors.slate,
    'WITHDRAWN': AppColors.slate,
    'ENDED': AppColors.slate,
    'FILLED': _ink,
    'APPOINTED': _ink,
  };

  static String label(String status) => status
      .replaceAll('_', ' ')
      .toLowerCase()
      .replaceRange(0, 1, status.isEmpty ? '' : status[0]);

  /// Semantic colors are tuned for the surface they sit on: amber darkens on
  /// paper, while slate and teal lift on the petrol-dark surface. The mapped
  /// foregrounds meet AA on their 13% tints without changing the palette.
  static Color readableForeground(Color semantic, Brightness brightness) {
    final light = brightness == Brightness.light;
    if (semantic == AppColors.signal) {
      return light ? _signalText : _signalTextOnInk;
    }
    if (semantic == AppColors.slate) {
      return light ? AppColors.slate : const Color(0xFFB8C7C9);
    }
    if (semantic == AppColors.inkSoft) {
      return light ? AppColors.inkSoft : const Color(0xFFD6E2E4);
    }
    if (semantic == AppColors.verified) {
      return light ? _verifiedText : const Color(0xFF63C2B4);
    }
    if (semantic == AppColors.danger) {
      return light ? _dangerText : const Color(0xFFF08A7B);
    }
    return semantic;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = _colors[status] ?? theme.colorScheme.primary;
    final color = readableForeground(semantic, theme.brightness);
    final l10n = uiLocalizations(context);
    final statusLabel = label(status);
    // A status change is a restrained tint transition, also disabled when the
    // person has asked for reduced motion.
    final duration = AppMotion.resolved(context, AppMotion.quick);
    return Semantics(
      container: true,
      label: l10n == null ? statusLabel : '${l10n.status}: $statusLabel',
      child: AnimatedContainer(
        duration: duration,
        curve: AppMotion.expressive,
        padding: EdgeInsets.symmetric(
          horizontal: dense ? 7 : 11,
          vertical: dense ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: semantic.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: semantic.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ),
            SizedBox(width: dense ? 4 : 6),
            Flexible(
              child: Text(
                statusLabel,
                style: TextStyle(
                  color: color,
                  fontFamily: 'IBMPlexSans',
                  fontSize: dense ? 10.5 : 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Verified form text field with optional numeric keyboard.
class AppTextFormField extends StatelessWidget {
  const AppTextFormField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.numeric = false,
    this.decimal = false,
    this.maxLines = 1,
    this.enabled = true,
    this.prefixText,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final bool numeric;
  final bool decimal;
  final int maxLines;
  final bool enabled;
  final String? prefixText;

  @override
  Widget build(BuildContext context) {
    final l10n = uiLocalizations(context);
    // InputDecoration.errorText (set by FormField validation) is the existing
    // Material association between a field and its validation message.
    return TextFormField(
      controller: controller,
      enabled: enabled,
      maxLines: maxLines,
      keyboardType: decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : numeric
          ? TextInputType.number
          : TextInputType.text,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixText: prefixText,
      ),
      validator:
          validator ??
          (value) => value == null || value.trim().isEmpty
              ? l10n == null
                    ? '$label is required'
                    : l10n.fieldRequired(label)
              : null,
    );
  }
}

String? positiveNumberValidator(
  String? value, {
  bool allowZero = false,
  AppLocalizations? l10n,
}) {
  if (value == null || value.trim().isEmpty) {
    return l10n?.valueRequired ?? 'Required';
  }
  final parsed = double.tryParse(value.trim());
  if (parsed == null || !parsed.isFinite) {
    return l10n?.invalidNumber ?? 'Enter a valid number';
  }
  if (allowZero ? parsed < 0 : parsed <= 0) {
    return allowZero
        ? (l10n?.cannotBeNegative ?? 'Cannot be negative')
        : (l10n?.mustBeGreaterThanZero ?? 'Must be greater than zero');
  }
  return null;
}

String? optionalNumberValidator(String? value, {AppLocalizations? l10n}) {
  if (value == null || value.trim().isEmpty) return null;
  final parsed = double.tryParse(value.trim());
  if (parsed == null || !parsed.isFinite) {
    return l10n?.invalidNumber ?? 'Enter a valid number';
  }
  if (parsed < 0) return l10n?.cannotBeNegative ?? 'Cannot be negative';
  return null;
}
