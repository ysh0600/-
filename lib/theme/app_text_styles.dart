import 'package:flutter/material.dart';

/// 화면에서 상수(const)로 바로 쓰는 글자 스타일. 크기와 굵기는 app_theme.dart의
/// textTheme과 같은 값이라, Theme의 스타일과 모양이 어긋나지 않는다.
class AppTextStyles {
  const AppTextStyles._();

  static const TextStyle titleLarge = TextStyle(
    fontFamily: 'Manrope',
    fontSize: 22,
    fontWeight: FontWeight.w800,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: 'Manrope',
    fontSize: 18,
    fontWeight: FontWeight.w800,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: 'Manrope',
    fontSize: 14,
    height: 1.4,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: 'Manrope',
    fontSize: 13,
  );
}
