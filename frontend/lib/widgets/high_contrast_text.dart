import 'package:flutter/material.dart';

class HighContrastText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextAlign? textAlign;

  const HighContrastText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Force high contrast colors
    final highContrastColor = isDark ? Colors.white : Colors.black;
    
    return Text(
      text,
      style: (style ?? const TextStyle()).copyWith(
        color: highContrastColor,
      ),
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
    );
  }
}

class HighContrastRichText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final Color? accentColor;

  const HighContrastRichText(
    this.text, {
    super.key,
    this.style,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Force high contrast colors
    final highContrastColor = isDark ? Colors.white : Colors.black;
    final accent = accentColor ?? (isDark ? Colors.yellow.shade300 : Colors.blue.shade700);
    
    return Text(
      text,
      style: (style ?? const TextStyle()).copyWith(
        color: highContrastColor,
      ),
    );
  }
}