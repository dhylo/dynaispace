import 'package:flutter/material.dart';

/// DynaiSpace design tokens.
///
/// Brand: DynaiSpace — Everything works better together.
/// Palet diambil dari DynaiSpace Brand Handoff. Primary action memakai blue,
/// violet hanya sebagai aksen sekunder.
abstract final class MacColors {
  // Brand palette
  static const brand950 = Color(0xFF07142F);
  static const brand900 = Color(0xFF0B1D43);
  static const brand700 = Color(0xFF174FCB);
  static const brand600 = Color(0xFF2563EB);
  static const brand500 = Color(0xFF3B82F6);
  static const brand400 = Color(0xFF38BDF8);
  static const brand300 = Color(0xFF93C5FD);
  static const accentViolet = Color(0xFF8B7CFF);

  // Neutral palette
  static const neutral950 = Color(0xFF111827);
  static const neutral600 = Color(0xFF64748B);
  static const neutral200 = Color(0xFFE2E8F0);
  static const neutral50 = Color(0xFFF8FAFC);

  // Semantic aliases (dipakai komponen yang sudah ada)
  static const accent = brand600;
  static const accentDark = brand500;
  static const windowLight = neutral50;
  static const windowDark = brand950;
  static const sidebarLight = Color(0xFFF1F5FD);
  static const sidebarDark = brand900;
  static const surfaceLight = Colors.white;
  static const surfaceDark = Color(0xFF0F2247);
  static const separatorLight = neutral200;
  static const separatorDark = Color(0xFF243B6B);
  static const textLight = neutral950;
  static const textDark = Color(0xFFF8FAFC);
  static const secondaryLight = neutral600;
  static const secondaryDark = Color(0xFFA9B8D4);
  static const danger = Color(0xFFDC2626);
  static const dangerDark = Color(0xFFF87171);
  // Status colors
  static const statusSuccess = Color(0xFF22C55E);
  static const statusWarning = Color(0xFFF97316);
  static const statusError = Color(0xFFEF4444);
  static const statusNeutral = Color(0xFF6B7280);
  static const statusSuccessLight = Color(0xFF15803D);
  static const statusWarningLight = Color(0xFFD97706);
  static const statusErrorLight = Color(0xFFB91C1C);
}

abstract final class MacMetrics {
  static const sidebarWidth = 256.0;
  static const sidebarCollapsedWidth = 72.0;
  static const toolbarHeight = 52.0;
  static const controlHeight = 32.0;
  static const rowHeight = 40.0;
  static const radius = 8.0;
  static const smallRadius = 10.0;
  static const cardRadius = 14.0;
  static const pagePadding = 24.0;
}
