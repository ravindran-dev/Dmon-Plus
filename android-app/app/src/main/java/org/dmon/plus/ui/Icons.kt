// SPDX-License-Identifier: MIT
package org.dmon.plus.ui

import androidx.compose.foundation.Canvas
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke

@Composable
fun IconMenu(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.085f
    val x0 = size.width * 0.14f
    val x1 = size.width * 0.86f
    for (f in listOf(0.26f, 0.50f, 0.74f)) {
        drawLine(color, Offset(x0, size.height * f), Offset(x1, size.height * f), sw, StrokeCap.Round)
    }
}

@Composable
fun IconDevices(color: Color, modifier: Modifier = Modifier, bgColor: Color = Color(0xFF0A0D0E)) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    // Monitor
    drawRoundRect(
        color = color,
        topLeft = Offset(size.width * 0.10f, size.height * 0.18f),
        size = Size(size.width * 0.66f, size.height * 0.46f),
        cornerRadius = CornerRadius(size.minDimension * 0.08f),
        style = Stroke(sw),
    )
    // Stand
    drawLine(color, Offset(size.width * 0.28f, size.height * 0.76f), Offset(size.width * 0.54f, size.height * 0.76f), sw, StrokeCap.Round)
    // Phone
    drawRoundRect(
        color = bgColor,
        topLeft = Offset(size.width * 0.60f, size.height * 0.36f),
        size = Size(size.width * 0.30f, size.height * 0.48f),
        cornerRadius = CornerRadius(size.minDimension * 0.07f),
    )
    drawRoundRect(
        color = color,
        topLeft = Offset(size.width * 0.60f, size.height * 0.36f),
        size = Size(size.width * 0.30f, size.height * 0.48f),
        cornerRadius = CornerRadius(size.minDimension * 0.07f),
        style = Stroke(sw),
    )
}

@Composable
fun IconTransfers(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.085f
    // Top right arrow
    drawLine(color, Offset(size.width * 0.18f, size.height * 0.34f), Offset(size.width * 0.80f, size.height * 0.34f), sw, StrokeCap.Round)
    val p1 = Path().apply {
        moveTo(size.width * 0.64f, size.height * 0.18f)
        lineTo(size.width * 0.82f, size.height * 0.34f)
        lineTo(size.width * 0.64f, size.height * 0.50f)
    }
    drawPath(p1, color, style = Stroke(sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
    // Bottom left arrow
    drawLine(color, Offset(size.width * 0.82f, size.height * 0.66f), Offset(size.width * 0.20f, size.height * 0.66f), sw, StrokeCap.Round)
    val p2 = Path().apply {
        moveTo(size.width * 0.36f, size.height * 0.50f)
        lineTo(size.width * 0.18f, size.height * 0.66f)
        lineTo(size.width * 0.36f, size.height * 0.82f)
    }
    drawPath(p2, color, style = Stroke(sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

@Composable
fun IconBell(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    val bell = Path().apply {
        moveTo(size.width * 0.20f, size.height * 0.72f)
        lineTo(size.width * 0.80f, size.height * 0.72f)
        lineTo(size.width * 0.72f, size.height * 0.48f)
        cubicTo(size.width * 0.72f, size.height * 0.24f, size.width * 0.62f, size.height * 0.16f, size.width * 0.50f, size.height * 0.16f)
        cubicTo(size.width * 0.38f, size.height * 0.16f, size.width * 0.28f, size.height * 0.24f, size.width * 0.28f, size.height * 0.48f)
        close()
    }
    drawPath(bell, color, style = Stroke(sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
    drawArc(
        color = color,
        startAngle = 0f,
        sweepAngle = 180f,
        useCenter = false,
        topLeft = Offset(size.width * 0.41f, size.height * 0.70f),
        size = Size(size.width * 0.18f, size.height * 0.16f),
        style = Stroke(sw, cap = StrokeCap.Round),
    )
}

@Composable
fun IconSettings(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    val r = size.minDimension * 0.085f
    val rows = listOf(0.26f to 0.36f, 0.50f to 0.66f, 0.74f to 0.44f)
    for ((y, cx) in rows) {
        drawLine(color, Offset(size.width * 0.14f, size.height * y), Offset(size.width * (cx - 0.10f), size.height * y), sw, StrokeCap.Round)
        drawLine(color, Offset(size.width * (cx + 0.10f), size.height * y), Offset(size.width * 0.86f, size.height * y), sw, StrokeCap.Round)
        drawCircle(color, r, Offset(size.width * cx, size.height * y), style = Stroke(sw))
    }
}

@Composable
fun IconFileArrow(color: Color, upload: Boolean, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    val doc = Path().apply {
        moveTo(size.width * 0.22f, size.height * 0.14f)
        lineTo(size.width * 0.60f, size.height * 0.14f)
        lineTo(size.width * 0.78f, size.height * 0.32f)
        lineTo(size.width * 0.78f, size.height * 0.86f)
        lineTo(size.width * 0.22f, size.height * 0.86f)
        close()
    }
    drawPath(doc, color, style = Stroke(sw, join = StrokeJoin.Round))
    drawLine(color, Offset(size.width * 0.50f, size.height * 0.40f), Offset(size.width * 0.50f, size.height * 0.70f), sw, StrokeCap.Round)
    val head = Path().apply {
        if (upload) {
            moveTo(size.width * 0.38f, size.height * 0.52f)
            lineTo(size.width * 0.50f, size.height * 0.40f)
            lineTo(size.width * 0.62f, size.height * 0.52f)
        } else {
            moveTo(size.width * 0.38f, size.height * 0.58f)
            lineTo(size.width * 0.50f, size.height * 0.70f)
            lineTo(size.width * 0.62f, size.height * 0.58f)
        }
    }
    drawPath(head, color, style = Stroke(sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

@Composable
fun IconClipboard(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    drawRoundRect(color, Offset(size.width * 0.22f, size.height * 0.20f), Size(size.width * 0.56f, size.height * 0.66f), CornerRadius(size.minDimension * 0.08f), style = Stroke(sw))
    drawRoundRect(color, Offset(size.width * 0.36f, size.height * 0.12f), Size(size.width * 0.28f, size.height * 0.15f), CornerRadius(size.minDimension * 0.05f), style = Stroke(sw))
    drawLine(color, Offset(size.width * 0.34f, size.height * 0.48f), Offset(size.width * 0.66f, size.height * 0.48f), sw, StrokeCap.Round)
    drawLine(color, Offset(size.width * 0.34f, size.height * 0.64f), Offset(size.width * 0.58f, size.height * 0.64f), sw, StrokeCap.Round)
}

@Composable
fun IconMusic(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.085f
    drawLine(color, Offset(size.width * 0.38f, size.height * 0.68f), Offset(size.width * 0.38f, size.height * 0.24f), sw, StrokeCap.Round)
    drawLine(color, Offset(size.width * 0.74f, size.height * 0.60f), Offset(size.width * 0.74f, size.height * 0.18f), sw, StrokeCap.Round)
    drawLine(color, Offset(size.width * 0.38f, size.height * 0.24f), Offset(size.width * 0.74f, size.height * 0.18f), sw, StrokeCap.Round)
    drawCircle(color, size.minDimension * 0.11f, Offset(size.width * 0.28f, size.height * 0.70f), style = Stroke(sw))
    drawCircle(color, size.minDimension * 0.11f, Offset(size.width * 0.64f, size.height * 0.62f), style = Stroke(sw))
}

@Composable
fun IconLock(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    drawRoundRect(color, Offset(size.width * 0.22f, size.height * 0.44f), Size(size.width * 0.56f, size.height * 0.42f), CornerRadius(size.minDimension * 0.09f), style = Stroke(sw))
    drawArc(color, 180f, 180f, false, Offset(size.width * 0.32f, size.height * 0.16f), Size(size.width * 0.36f, size.height * 0.46f), style = Stroke(sw, cap = StrokeCap.Round))
}

@Composable
fun IconWifi(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.09f
    for (r in listOf(0.85f, 0.58f, 0.32f)) {
        val w = size.width * r
        val h = size.height * r
        drawArc(color, 225f, 90f, false, Offset((size.width - w) / 2f, size.height * 0.80f - h * 0.72f), Size(w, h), style = Stroke(sw, cap = StrokeCap.Round))
    }
    drawCircle(color, size.minDimension * 0.065f, Offset(size.width * 0.50f, size.height * 0.78f))
}

@Composable
fun IconPlus(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.09f
    drawLine(color, Offset(size.width * 0.50f, size.height * 0.18f), Offset(size.width * 0.50f, size.height * 0.82f), sw, StrokeCap.Round)
    drawLine(color, Offset(size.width * 0.18f, size.height * 0.50f), Offset(size.width * 0.82f, size.height * 0.50f), sw, StrokeCap.Round)
}

@Composable
fun IconInfo(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.08f
    drawCircle(color, size.minDimension * 0.38f, center, style = Stroke(sw))
    drawCircle(color, size.minDimension * 0.05f, Offset(center.x, size.height * 0.33f))
    drawLine(color, Offset(center.x, size.height * 0.46f), Offset(center.x, size.height * 0.69f), sw, StrokeCap.Round)
}

@Composable
fun IconChevronDown(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.11f
    val p = Path().apply {
        moveTo(size.width * 0.22f, size.height * 0.36f)
        lineTo(size.width * 0.50f, size.height * 0.66f)
        lineTo(size.width * 0.78f, size.height * 0.36f)
    }
    drawPath(p, color, style = Stroke(sw, cap = StrokeCap.Round, join = StrokeJoin.Round))
}

@Composable
fun IconPlay(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val p = Path().apply {
        moveTo(size.width * 0.28f, size.height * 0.18f)
        lineTo(size.width * 0.82f, size.height * 0.50f)
        lineTo(size.width * 0.28f, size.height * 0.82f)
        close()
    }
    drawPath(p, color)
}

@Composable
fun IconPause(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val w = size.width * 0.18f
    val h = size.height * 0.64f
    val y = size.height * 0.18f
    val r = CornerRadius(w * 0.35f)
    drawRoundRect(color, Offset(size.width * 0.24f, y), Size(w, h), r)
    drawRoundRect(color, Offset(size.width * 0.58f, y), Size(w, h), r)
}

@Composable
fun IconPrev(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val barW = size.width * 0.11f
    drawRoundRect(color, Offset(size.width * 0.20f, size.height * 0.22f), Size(barW, size.height * 0.56f), CornerRadius(barW * 0.4f))
    val p = Path().apply {
        moveTo(size.width * 0.78f, size.height * 0.22f)
        lineTo(size.width * 0.36f, size.height * 0.50f)
        lineTo(size.width * 0.78f, size.height * 0.78f)
        close()
    }
    drawPath(p, color)
}

@Composable
fun IconNext(color: Color, modifier: Modifier = Modifier) = Canvas(modifier) {
    val barW = size.width * 0.11f
    drawRoundRect(color, Offset(size.width * 0.69f, size.height * 0.22f), Size(barW, size.height * 0.56f), CornerRadius(barW * 0.4f))
    val p = Path().apply {
        moveTo(size.width * 0.22f, size.height * 0.22f)
        lineTo(size.width * 0.64f, size.height * 0.50f)
        lineTo(size.width * 0.22f, size.height * 0.78f)
        close()
    }
    drawPath(p, color)
}

@Composable
fun IconVolume(color: Color, muted: Boolean, modifier: Modifier = Modifier) = Canvas(modifier) {
    val sw = size.minDimension * 0.085f
    val speaker = Path().apply {
        moveTo(size.width * 0.16f, size.height * 0.38f)
        lineTo(size.width * 0.32f, size.height * 0.38f)
        lineTo(size.width * 0.50f, size.height * 0.22f)
        lineTo(size.width * 0.50f, size.height * 0.78f)
        lineTo(size.width * 0.32f, size.height * 0.62f)
        lineTo(size.width * 0.16f, size.height * 0.62f)
        close()
    }
    drawPath(speaker, color)
    if (muted) {
        drawLine(color, Offset(size.width * 0.62f, size.height * 0.36f), Offset(size.width * 0.86f, size.height * 0.64f), sw, StrokeCap.Round)
        drawLine(color, Offset(size.width * 0.86f, size.height * 0.36f), Offset(size.width * 0.62f, size.height * 0.64f), sw, StrokeCap.Round)
    } else {
        drawArc(color, -45f, 90f, false, Offset(size.width * 0.44f, size.height * 0.32f), Size(size.width * 0.26f, size.height * 0.36f), style = Stroke(sw, cap = StrokeCap.Round))
        drawArc(color, -45f, 90f, false, Offset(size.width * 0.46f, size.height * 0.20f), Size(size.width * 0.40f, size.height * 0.60f), style = Stroke(sw, cap = StrokeCap.Round))
    }
}
