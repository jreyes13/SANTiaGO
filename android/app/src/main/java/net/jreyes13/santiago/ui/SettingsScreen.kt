package net.jreyes13.santiago.ui

import androidx.compose.foundation.layout.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.unit.dp
import net.jreyes13.santiago.core.models.BridgeSettings

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsScreen(
    settings: BridgeSettings,
    initialApiKey: String,
    onSave: (BridgeSettings, String) -> Unit,
    onDismiss: () -> Unit
) {
    var apiKey by remember { mutableStateOf(initialApiKey) }
    var modelName by remember { mutableStateOf(settings.modelName) }
    var voiceName by remember { mutableStateOf(settings.voiceName) }
    var useMock by remember { mutableStateOf(settings.useMockGlasses) }
    var fps by remember { mutableFloatStateOf(settings.videoFps) }
    var customPrompt by remember { mutableStateOf(settings.customSystemPrompt) }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Ajustes") },
                actions = {
                    TextButton(onClick = {
                        onSave(
                            settings.copy(
                                modelName = modelName,
                                voiceName = voiceName,
                                useMockGlasses = useMock,
                                videoFps = fps,
                                customSystemPrompt = customPrompt
                            ),
                            apiKey
                        )
                    }) {
                        Text("Guardar")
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
                label = { Text("Modelo Live") },
                modifier = Modifier.fillMaxWidth()
            )
            OutlinedTextField(
                value = voiceName,
                onValueChange = { voiceName = it },
                label = { Text("Voz") },
                modifier = Modifier.fillMaxWidth()
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Text("Usar Mock Device (sin gafas)")
                Switch(checked = useMock, onCheckedChange = { useMock = it })
            }
            Text("FPS Cámara: ${"%.1f".format(fps)}")
            Slider(value = fps, onValueChange = { fps = it }, valueRange = 0.5f..2.0f, steps = 2)

            OutlinedTextField(
                value = customPrompt,
                onValueChange = { customPrompt = it },
                label = { Text("System Prompt personalizado (opcional)") },
                modifier = Modifier.fillMaxWidth(),
                minLines = 3
            )
            TextButton(onClick = onDismiss) { Text("Cancelar") }
        }
    }
}
