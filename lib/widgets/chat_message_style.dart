import 'package:flutter/widgets.dart';

const excludedBubbleColor = Color(0xFFE0E1E4);
const excludedMessageColor = Color(0xFF5B5E64);

TextStyle chatPreviewStyle(TextStyle base, {required bool excluded}) => excluded
    ? base.copyWith(color: const Color(0xFF74777D), fontWeight: FontWeight.w400)
    : base;
