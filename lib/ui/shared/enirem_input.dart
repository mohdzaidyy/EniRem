import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Text input with an always-visible label above a filled surface box.
class EniRemTextField extends StatelessWidget {
  const EniRemTextField({
    required this.label,
    this.controller,
    this.hintText,
    this.helperText,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.maxLines = 1,
    this.enabled = true,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.onSubmitted,
    super.key,
  });

  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int maxLines;
  final bool enabled;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: EniRemTypography.label),
        const SizedBox(height: EniRemSpacing.sm),
        TextField(
          controller: controller,
          enabled: enabled,
          maxLines: maxLines,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: EniRemTypography.body,
          cursorColor: EniRemColors.primary,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: EniRemTypography.body.copyWith(
              color: EniRemColors.inkMuted,
            ),
            helperText: helperText,
            helperStyle: EniRemTypography.chip.copyWith(
              color: EniRemColors.inkMuted,
              fontWeight: FontWeight.w400,
            ),
            errorText: errorText,
            errorMaxLines: 2,
            errorStyle: EniRemTypography.chip.copyWith(
              color: EniRemColors.danger,
            ),
            filled: true,
            fillColor: enabled ? EniRemColors.surface : EniRemColors.neutralBg,
            prefixIcon: prefixIcon,
            suffixIcon: suffixIcon,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: EniRemSpacing.md,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(color: EniRemColors.control),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(color: EniRemColors.control),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(
                color: EniRemColors.primary,
                width: 2,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(
                color: EniRemColors.danger,
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(
                color: EniRemColors.danger,
                width: 2,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: EniRemRadii.inputBorder,
              borderSide: const BorderSide(color: EniRemColors.line),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pill search bar inspired by references 01 and 02.
class EniRemSearchField extends StatelessWidget {
  const EniRemSearchField({
    required this.hintText,
    this.controller,
    this.onChanged,
    this.onClear,
    super.key,
  });

  final String hintText;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final bool hasText = controller != null && controller!.text.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        borderRadius: EniRemRadii.pillBorder,
        boxShadow: kEniRemCardShadow,
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        style: EniRemTypography.body,
        cursorColor: EniRemColors.primary,
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: EniRemTypography.body.copyWith(
            color: EniRemColors.inkMuted,
          ),
          filled: true,
          fillColor: EniRemColors.surface,
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: EniRemColors.inkMuted,
          ),
          suffixIcon: hasText && onClear != null
              ? IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(
                    Icons.close_rounded,
                    color: EniRemColors.inkMuted,
                  ),
                  onPressed: onClear,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: EniRemSpacing.md,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: EniRemRadii.pillBorder,
            borderSide: const BorderSide(color: EniRemColors.control),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: EniRemRadii.pillBorder,
            borderSide: const BorderSide(color: EniRemColors.control),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: EniRemRadii.pillBorder,
            borderSide: const BorderSide(
              color: EniRemColors.primary,
              width: 2,
            ),
          ),
        ),
      ),
    );
  }
}
