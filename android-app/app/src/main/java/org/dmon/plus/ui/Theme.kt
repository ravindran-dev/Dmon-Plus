// SPDX-License-Identifier: MIT
package org.dmon.plus.ui

import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import org.dmon.plus.R
import org.dmon.plus.net.DmonThemeColors

val JetBrainsMono = FontFamily(
    Font(R.font.jetbrains_mono_regular, FontWeight.Normal),
    Font(R.font.jetbrains_mono_medium, FontWeight.Medium),
    Font(R.font.jetbrains_mono_semibold, FontWeight.SemiBold),
    Font(R.font.jetbrains_mono_bold, FontWeight.Bold),
)

val DmonThemes: List<DmonThemeColors> = listOf(
    DmonThemeColors("Dmon Void", true, 0xFF090B0E, 0xFF101419, 0xFF181D24, 0xFF222831, 0xFF2A323C, 0xFFF4F6F8, 0xFFA4ADB8, 0xFFB8F53D, 0xFF0B1003),
    DmonThemeColors("Dmon AMOLED", true, 0xFF000000, 0xFF050607, 0xFF0D1013, 0xFF161A1F, 0xFF20262D, 0xFFF4F6F8, 0xFFA4ADB8, 0xFFB8F53D, 0xFF0B1003),
    DmonThemeColors("Dmon Aurora", true, 0xFF070B12, 0xFF0C1320, 0xFF121C2B, 0xFF1A2638, 0xFF25354B, 0xFFEEF4FA, 0xFF9FB2C7, 0xFF5EF0B4, 0xFF03140C),
    DmonThemeColors("Dmon Carbon", true, 0xFF161616, 0xFF1E1E1E, 0xFF262626, 0xFF333333, 0xFF454545, 0xFFF4F4F4, 0xFFC6C6C6, 0xFF4F9DFF, 0xFF03101F),
    DmonThemeColors("Dmon Clay", false, 0xFFF9D8CC, 0xFFFFEDE7, 0xFFFFEDE7, 0xFFF1C4B4, 0xFFD49C88, 0xFF2E140A, 0xFF4A2618, 0xFF963800, 0xFFFFF3EE),
    DmonThemeColors("Dmon Cyberpunk", true, 0xFF0A0812, 0xFF110E1C, 0xFF1A1629, 0xFF251F3A, 0xFF352D50, 0xFFF5F3FB, 0xFFB0A9C6, 0xFFB07CFF, 0xFF13072B),
    DmonThemeColors("Dmon Dune", true, 0xFF121110, 0xFF1A1917, 0xFF23211E, 0xFF2D2A26, 0xFF3D3933, 0xFFF3EFE8, 0xFFBBB4A8, 0xFFDCC296, 0xFF1F180B),
    DmonThemeColors("Dmon Dusk", true, 0xFF100D14, 0xFF17131C, 0xFF201A27, 0xFF2A2332, 0xFF3A3145, 0xFFF3EEF5, 0xFFBCB0C4, 0xFFE3A6B8, 0xFF25101A),
    DmonThemeColors("Dmon Ember", true, 0xFF0D0A08, 0xFF15100C, 0xFF1E1712, 0xFF281F18, 0xFF382B21, 0xFFF7F1EC, 0xFFBEAFA2, 0xFFFF8A3D, 0xFF1A0B02),
    DmonThemeColors("Dmon Frost", false, 0xFFECECEC, 0xFFF5F5F5, 0xFFF5F5F5, 0xFFE0E0E0, 0xFFB8B8B8, 0xFF141414, 0xFF2E2E2E, 0xFF1A1A1A, 0xFFF5F5F5),
    DmonThemeColors("Dmon Minimal", true, 0xFF0B0B0C, 0xFF111113, 0xFF18181B, 0xFF212124, 0xFF2C2C30, 0xFFEDEDEF, 0xFFA3A3AA, 0xFFB8F53D, 0xFF0B1003),
    DmonThemeColors("Dmon Mono", true, 0xFF0A0A0B, 0xFF111112, 0xFF1A1A1C, 0xFF222225, 0xFF2E2E31, 0xFFE4E4E6, 0xFFA8A8AD, 0xFFCFCFD2, 0xFF0A0A0B),
)

private val DmonTypography = Typography(
    displaySmall = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Bold, fontSize = 30.sp, lineHeight = 36.sp),
    headlineSmall = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Bold, fontSize = 22.sp, lineHeight = 28.sp),
    titleLarge = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Bold, fontSize = 20.sp, lineHeight = 26.sp),
    titleMedium = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.SemiBold, fontSize = 17.sp, lineHeight = 22.sp),
    bodyLarge = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Medium, fontSize = 15.sp, lineHeight = 22.sp),
    bodyMedium = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Medium, fontSize = 14.sp, lineHeight = 20.sp),
    bodySmall = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Normal, fontSize = 12.sp, lineHeight = 16.sp),
    labelLarge = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, lineHeight = 18.sp),
    labelMedium = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.SemiBold, fontSize = 12.sp, lineHeight = 16.sp),
    labelSmall = TextStyle(fontFamily = JetBrainsMono, fontWeight = FontWeight.Medium, fontSize = 11.sp, lineHeight = 14.sp),
)

@Composable
fun DmonPlusTheme(colors: DmonThemeColors, content: @Composable () -> Unit) {
    val fg = Color(colors.fg)
    val scheme = if (colors.isDark) {
        darkColorScheme(
            primary = Color(colors.accent),
            onPrimary = Color(colors.onAccent),
            background = Color(colors.bg),
            onBackground = fg,
            surface = Color(colors.surface),
            onSurface = fg,
            surfaceVariant = Color(colors.elevated),
            onSurfaceVariant = Color(colors.fg2),
            surfaceContainerLow = Color(colors.bg1),
            surfaceContainer = Color(colors.surface),
            surfaceContainerHigh = Color(colors.elevated),
            outline = Color(colors.border),
            outlineVariant = Color(colors.border),
        )
    } else {
        lightColorScheme(
            primary = Color(colors.accent),
            onPrimary = Color(colors.onAccent),
            background = Color(colors.bg),
            onBackground = fg,
            surface = Color(colors.surface),
            onSurface = fg,
            surfaceVariant = Color(colors.elevated),
            onSurfaceVariant = Color(colors.fg2),
            surfaceContainerLow = Color(colors.bg1),
            surfaceContainer = Color(colors.surface),
            surfaceContainerHigh = Color(colors.elevated),
            outline = Color(colors.border),
            outlineVariant = Color(colors.border),
        )
    }

    MaterialTheme(
        colorScheme = scheme,
        typography = DmonTypography,
    ) {
        CompositionLocalProvider(LocalContentColor provides fg, content = content)
    }
}
