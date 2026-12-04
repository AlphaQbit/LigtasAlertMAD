import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'radius.dart';
import 'tokens.dart';
import 'typography.dart';

class LigtasTheme {
  LigtasTheme._();

  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final surface = dark ? LigtasColors.darkSurface : LigtasColors.surface;
    final background = dark
        ? LigtasColors.darkBackground
        : LigtasColors.background;
    final text = dark ? LigtasColors.darkTextPrimary : LigtasColors.textPrimary;
    final muted = dark
        ? LigtasColors.darkTextSecondary
        : LigtasColors.textSecondary;
    final border = dark ? LigtasColors.darkBorder : LigtasColors.border;
    final field = dark
        ? LigtasColors.darkFieldBackground
        : LigtasColors.fieldBackground;
    final error = dark ? const Color(0xFFFCA5A5) : LigtasColors.primaryHover;
    final link = dark ? const Color(0xFFFF7A85) : LigtasColors.primaryHover;
    final systemUi = SystemUiOverlayStyle(
      statusBarColor: dark ? LigtasColors.ink : LigtasColors.inkLight,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: surface,
      systemNavigationBarIconBrightness: dark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarDividerColor: border,
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LigtasRadius.control),
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(LigtasRadius.control),
      borderSide: BorderSide(color: border, width: 1.5),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: LigtasColors.primary,
        brightness: brightness,
        primary: LigtasColors.primary,
        onPrimary: Colors.white,
        secondary: muted,
        onSecondary: background,
        surface: surface,
        onSurface: text,
        onSurfaceVariant: muted,
        outline: dark ? LigtasColors.darkLineStrong : LigtasColors.lineStrong,
        outlineVariant: border,
        error: error,
        onError: dark ? LigtasColors.ink : Colors.white,
      ),
      scaffoldBackgroundColor: background,
      canvasColor: surface,
      textTheme: ThemeData(brightness: brightness, useMaterial3: true).textTheme
          .apply(bodyColor: text, displayColor: text)
          .copyWith(
            bodySmall: LigtasTypography.bodySecondary.copyWith(color: muted),
          ),
      iconTheme: IconThemeData(color: muted),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? LigtasColors.ink : LigtasColors.inkLight,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: systemUi,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: LigtasTypography.displaySmall.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w800,
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: LigtasColors.primary,
        unselectedItemColor: muted,
        selectedLabelStyle: LigtasTypography.badge.copyWith(fontSize: 11),
        unselectedLabelStyle: LigtasTypography.badge.copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        hintStyle: LigtasTypography.bodySecondary.copyWith(color: muted),
        labelStyle: TextStyle(color: dark ? LigtasColors.darkAuthLabel : text),
        prefixIconColor: muted,
        suffixIconColor: muted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: LigtasColors.primary, width: 2),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: error, width: 1.5),
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LigtasRadius.panel),
          side: BorderSide(color: border),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(color: border, thickness: 1),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: link),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: LigtasColors.primaryHover,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: shape,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: LigtasColors.primaryHover,
          foregroundColor: Colors.white,
          shape: shape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          side: const BorderSide(color: LigtasColors.primary, width: 2),
          shape: shape,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? LigtasColors.primaryHover
              : null,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: LigtasTypography.displaySmall.copyWith(color: text),
        contentTextStyle: LigtasTypography.body.copyWith(color: muted),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LigtasRadius.panel),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: LigtasColors.ink,
        contentTextStyle: LigtasTypography.body.copyWith(
          color: LigtasColors.darkTextPrimary,
        ),
        actionTextColor: const Color(0xFFFF7A85),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: LigtasColors.primary,
        linearTrackColor: dark ? LigtasColors.darkTrack : border,
      ),
    );
  }
}
