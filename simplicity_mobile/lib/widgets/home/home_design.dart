import 'package:flutter/material.dart';

const Color homeCardColor = Color(0xCC121213);
const Color homeDividerColor = Color(0xFF393939);
const Color homeMutedTextColor = Color(0xFFC9CDD2);
const Color homeSoftTextColor = Color(0xFFDEDEDE);

TextStyle homeTextStyle({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = Colors.white,
  double height = 1.3,
}) {
  return TextStyle(
    fontFamily: 'FS PF BeauSans Pro',
    fontFamilyFallback: const ['Barlow'],
    fontSize: size,
    fontWeight: weight,
    height: height,
    color: color,
  );
}
