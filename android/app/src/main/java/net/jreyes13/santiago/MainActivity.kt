package net.jreyes13.santiago

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.material3.MaterialTheme
import net.jreyes13.santiago.ui.BrandTheme
import net.jreyes13.santiago.ui.MainScreen

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(colorScheme = BrandTheme.ColorScheme) {
                MainScreen()
            }
        }
    }
}
