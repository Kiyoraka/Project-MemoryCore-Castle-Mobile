import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/castle_theme.dart';

/// A place to type, on glass.
class GlassField extends StatelessWidget {
  const GlassField({
    super.key,
    required this.controller,
    required this.hint,
    this.icon,
    this.autofocus = false,
    this.lines = 1,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.hidden = false,
    this.capitalize = TextCapitalization.sentences,
    this.digits = false,
    this.arabic = false,
  });

  final TextEditingController controller;
  final String hint;
  final IconData? icon;
  final bool autofocus;

  /// The most lines it grows to before it scrolls.
  final int lines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// For a key: not shown, not learned by the keyboard.
  final bool hidden;
  final TextCapitalization capitalize;

  /// For a whole number.
  final bool digits;

  /// For Arabic, from right to left.
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final theme = CastleTheme.of(context);
    OutlineInputBorder edge(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: color),
    );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: 1,
      maxLines: hidden ? 1 : lines,
      keyboardType: digits ? TextInputType.number : null,
      inputFormatters: [
        if (digits) FilteringTextInputFormatter.digitsOnly,
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
      ],
      textDirection: arabic ? TextDirection.rtl : null,
      obscureText: hidden,
      enableSuggestions: !hidden,
      autocorrect: !hidden,
      textCapitalization: hidden ? TextCapitalization.none : capitalize,
      style: arabic ? theme.arabic(22) : theme.body,
      cursorColor: theme.accent,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: lines > 1 ? TextInputAction.newline : TextInputAction.done,
      decoration: InputDecoration(
        filled: true,
        fillColor: theme.cardBottom,
        hintText: hint,
        hintStyle: theme.bodySoft,
        prefixIcon: icon == null ? null : Icon(icon, color: theme.textSoft),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        enabledBorder: edge(theme.cardEdge),
        focusedBorder: edge(theme.accent),
      ),
    );
  }
}
