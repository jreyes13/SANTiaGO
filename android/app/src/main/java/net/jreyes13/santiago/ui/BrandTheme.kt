package net.jreyes13.santiago.ui

import androidx.compose.material3.darkColorScheme
import androidx.compose.ui.graphics.Color

object BrandTheme {
    val SurfaceDark = Color(0xFF232B35)
    val SurfaceCard = Color(0xFF2B3440)
    val SantGold = Color(0xFFB9995D)
    val IaSlateBlue = Color(0xFF738AAD)
    val GoSageGreen = Color(0xFF809A7F)
    val SurfaceLight = Color(0xFFF8FAFC)

    val ColorScheme = darkColorScheme(
        primary = IaSlateBlue,
        secondary = GoSageGreen,
        tertiary = SantGold,
        background = SurfaceDark,
        surface = SurfaceCard,
        onBackground = SurfaceLight,
        onSurface = SurfaceLight
    )
}
