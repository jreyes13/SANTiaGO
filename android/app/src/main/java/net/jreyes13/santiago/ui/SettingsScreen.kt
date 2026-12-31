package net.jreyes13.santiago.ui

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import net.jreyes13.santiago.core.models.AppLanguage
import net.jreyes13.santiago.core.models.BridgeSettings

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    settings: BridgeSettings,
    initialApiKey: String,
    onSave: (BridgeSettings, String) -> Unit,
    onDismiss: () -> Unit
) {
    var appLanguage by remember { mutableStateOf(settings.appLanguage) }
    var apiKey by remember { mutableStateOf(initialApiKey) }
    var modelName by remember { mutableStateOf(settings.modelName) }
    var voiceName by remember { mutableStateOf(settings.voiceName) }
    var useMock by remember { mutableStateOf(settings.useMockGlasses) }
    var fps by remember { mutableFloatStateOf(settings.videoFps) }
    var customPrompt by remember { mutableStateOf(settings.customSystemPrompt) }

    val isEs = appLanguage == AppLanguage.SPANISH

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(if (isEs) "Ajustes" else "Settings") },
                actions = {
                    TextButton(onClick = {
                        onSave(
                            settings.copy(
                                appLanguage = appLanguage,
                                modelName = modelName,
                                voiceName = voiceName,
                                useMockGlasses = useMock,
                                videoFps = fps,
                                customSystemPrompt = customPrompt
                            ),
                            apiKey
                        )
                    }) {
                        Text(if (isEs) "Guardar" else "Save")
                    }
                }
            )
        }
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(padding)
                .padding(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            Text(if (isEs) "Idioma de la App" else "App Language", style = MaterialTheme.typography.labelLarge)
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                AppLanguage.entries.forEach { lang ->
                    FilterChip(
                        selected = appLanguage == lang,
                        onClick = { appLanguage = lang },
                        label = { Text(lang.title) }
                    )
                }
            }

            OutlinedTextField(
                value = apiKey,
                onValueChange = { apiKey = it },
                label = { Text("Gemini API Key") },
                visualTransformation = PasswordVisualTransformation(),
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedTextField(
                value = modelName,
                onValueChange = { modelName = it },
                label = { Text(if (isEs) "Modelo Live" else "Live Model") },
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedTextField(
                value = voiceName,
                onValueChange = { voiceName = it },
                label = { Text(if (isEs) "Voz" else "Voice") },
                modifier = Modifier.fillMaxWidth()
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text(if (isEs) "Usar Mock Device (sin gafas)" else "Use Mock Device (no glasses)")
                Switch(checked = useMock, onCheckedChange = { useMock = it })
            }
            Text(if (isEs) "FPS Cámara: ${"%.1f".format(fps)}" else "Camera FPS: ${"%.1f".format(fps)}")
            Slider(value = fps, onValueChange = { fps = it }, valueRange = 0.5f..2.0f, steps = 2)

            OutlinedTextField(
                value = customPrompt,
                onValueChange = { customPrompt = it },
                label = { Text(if (isEs) "System Prompt personalizado (opcional)" else "Custom System Prompt (optional)") },
                modifier = Modifier.fillMaxWidth(),
                minLines = 3
            )
            TextButton(onClick = onDismiss) { Text(if (isEs) "Cancelar" else "Cancel") }
        }
    }
}
