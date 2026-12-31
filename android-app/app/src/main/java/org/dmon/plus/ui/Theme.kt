// SPDX-License-Identifier: MIT
package org.dmon.plus.ui

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import org.dmon.plus.net.DmonThemeColors

@Composable
fun DmonPlusTheme(colors: DmonThemeColors, content: @Composable () -> Unit) {
    val bg = Color(colors.bg)
    val surface = Color(colors.surface)
    val accent = Color(colors.accent)
    val text = Color(colors.text)
    val muted = Color(colors.muted)

    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = accent,
            onPrimary = Color(0xFF0A0C0E),
            background = bg,
            onBackground = text,
            surface = surface,
            onSurface = text,
            surfaceVariant = surface,
            onSurfaceVariant = muted,
        ),
        content = content,
    )
}
