package io.github.jqssun.airplay.ui.theme

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color

private val LightColors = lightColorScheme(
    primary = Color(0xFF0B62D6),
    onPrimary = Color.White,
    secondaryContainer = Color(0xFFD6E4FB),
    onSecondaryContainer = Color(0xFF06275A),
    background = Color(0xFFF9FAFC),
    surface = Color(0xFFF9FAFC),
    surfaceVariant = Color(0xFFECF0F6),
    onSurfaceVariant = Color(0xFF434A57),
    surfaceContainer = Color(0xFFECF0F6),
    surfaceContainerHighest = Color(0xFFE2E8F1)
)

private val DarkColors = darkColorScheme(
    primary = Color(0xFF8AB8FF),
    onPrimary = Color(0xFF00295E),
    secondaryContainer = Color(0xFF1E3F70),
    onSecondaryContainer = Color(0xFFD6E4FB),
    background = Color(0xFF101318),
    surface = Color(0xFF101318),
    surfaceVariant = Color(0xFF1C2129),
    onSurfaceVariant = Color(0xFFC1C8D4),
    surfaceContainer = Color(0xFF1C2129),
    surfaceContainerHighest = Color(0xFF282E38)
)

@Composable
fun AirPlayTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit
) {
    val colorScheme = if (darkTheme) DarkColors else LightColors

    MaterialTheme(colorScheme = colorScheme, content = content)
}
