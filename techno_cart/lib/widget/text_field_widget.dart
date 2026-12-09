import 'package:flutter/material.dart';
import 'package:techno_cart/typography.dart';


class InputTextField extends StatelessWidget {
  final TextEditingController? controller;
  final bool isValidatorEnable, enabled, isOnTapEnable, disableFocus;
  final String? Function(String?)? validator;
  final String? Function(String?)? onSaved;
  final IconData? prefixIcon;
  final String? hintText;
  final void Function()? onTap;
  final int? maxLines;
  final TextInputType? keyboardType;
  final bool readOnly;
  final bool obscureText;
  final Widget? suffixIcon;
  final void Function(String)? onChanged;

  const InputTextField({
    super.key,
    this.controller,
    this.isValidatorEnable = false,
    this.enabled = true,
    this.isOnTapEnable = false,
    this.disableFocus = false,
    this.validator,
    this.onSaved,
    this.prefixIcon,
    this.hintText,
    this.onTap,
    this.keyboardType,
    this.maxLines = 1, // Default to 1 for password fields
    this.readOnly = false,
    this.obscureText = false,
    this.suffixIcon,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      obscureText: obscureText,
      validator: isValidatorEnable ? validator : null,
      onSaved: onSaved,
      onChanged: onChanged,
      textAlignVertical: TextAlignVertical.center,
      keyboardType: keyboardType,
      maxLines: maxLines,
      readOnly: readOnly,
      focusNode: disableFocus ? FocusNode(canRequestFocus: false) : null,
      decoration: InputDecoration(
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(
            Radius.circular(12),
          ),
        ),
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
        suffixIcon: suffixIcon,
        hintText: hintText,
        hintStyle: const TextStyle(
          fontSize: bodyMedium,
          fontWeight: normal,
        ),
      ),
      onTap: isOnTapEnable ? onTap : null,
    );
  }
}