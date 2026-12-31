package net.jreyes13.santiago.ui

import android.Manifest
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.core.content.ContextCompat
import kotlinx.coroutines.launch
import net.jreyes13.santiago.core.audio.AudioEngine
import net.jreyes13.santiago.core.gemini.GeminiLiveClient
import net.jreyes13.santiago.core.gemini.GeminiSessionState
import net.jreyes13.santiago.core.models.AppLanguage
import net.jreyes13.santiago.core.models.BridgeMode
import net.jreyes13.santiago.core.models.BridgeSettings
import net.jreyes13.santiago.core.models.InterpreterRouting
import net.jreyes13.santiago.core.models.SupportedLanguage
import net.jreyes13.santiago.core.storage.SecurePrefs
import net.jreyes13.santiago.core.wearables.GlassesConnectionState
import net.jreyes13.santiago.core.wearables.MockWearablesProvider

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MainScreen() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val securePrefs = remember { SecurePrefs(context) }
    val wearablesProvider = remember { MockWearablesProvider() }
    val geminiClient = remember { GeminiLiveClient() }
    val audioEngine = remember { AudioEngine(context) }

    val micPermissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted) {
            audioEngine.onAudioInput = { geminiClient.sendAudioChunk(it) }
            geminiClient.onAudioOutput = { audioEngine.enqueueOutputAudio(it) }
            geminiClient.onInterrupted = { audioEngine.interrupt() }
            audioEngine.start(settings.interpreterRouting)
            geminiClient.connect(securePrefs.loadApiKey(), settings, selectedProfile)
        }
    }

    val glassesState by wearablesProvider.connectionState.collectAsState()
    val geminiState by geminiClient.state.collectAsState()
    val transcripts by geminiClient.transcripts.collectAsState()

    var selectedMode by remember { mutableStateOf(BridgeMode.LIVE_MULTIMODAL) }
    var selectedProfile by remember { mutableStateOf(selectedMode.defaultProfile()) }
    var settings by remember { mutableStateOf(BridgeSettings()) }
    var showSettings by remember { mutableStateOf(false) }
    val lang = settings.appLanguage
    val isEs = lang == AppLanguage.SPANISH

    if (showSettings) {
        SettingsScreen(
            settings = settings,
            initialApiKey = securePrefs.loadApiKey(),
            onSave = { newSettings, newKey ->
                settings = newSettings
                securePrefs.saveApiKey(newKey)
                showSettings = false
            },
            onDismiss = { showSettings = false }
        )
        return
    }

    Scaffold(
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        buildAnnotatedString {
                            withStyle(SpanStyle(color = BrandTheme.SantGold, fontWeight = FontWeight.ExtraBold)) {
                                append("SANT")
                            }
                            withStyle(SpanStyle(color = BrandTheme.IaSlateBlue, fontWeight = FontWeight.ExtraBold)) {
                                append("ia")
                            }
                            withStyle(SpanStyle(color = BrandTheme.GoSageGreen, fontWeight = FontWeight.ExtraBold)) {
                                append("GO")
                            }
                        }
                    )
                },
                actions = {
                    IconButton(onClick = { showSettings = true }) {
                        Icon(Icons.Default.Settings, contentDescription = if (isEs) "Ajustes" else "Settings")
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
            // Estado Gafas
            ElevatedCard(modifier = Modifier.fillMaxWidth()) {
                Row(
                    modifier = Modifier.padding(16.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Ray-Ban Meta Gen 2", style = MaterialTheme.typography.titleMedium)
                        val desc = when (val s = glassesState) {
                            is GlassesConnectionState.Disconnected ->
                                if (isEs) "Desconectadas (Mock: ${if (settings.useMockGlasses) "ON" else "OFF"})"
                                else "Disconnected (Mock: ${if (settings.useMockGlasses) "ON" else "OFF"})"
                            is GlassesConnectionState.Connecting ->
                                if (isEs) "Conectando con Meta DAT..." else "Connecting to Meta DAT..."
                            is GlassesConnectionState.Connected -> "${s.deviceName}${s.batteryPercent?.let { " • $it%" } ?: ""}"
                            is GlassesConnectionState.Error -> "Error: ${s.message}"
                        }
                        Text(desc, style = MaterialTheme.typography.bodySmall)
                    }
                    Button(onClick = {
                        scope.launch {
                            if (glassesState is GlassesConnectionState.Connected) {
                                wearablesProvider.disconnect()
                            } else {
                                wearablesProvider.connect()
                            }
                        }
                    }) {
                        Text(
                            if (glassesState is GlassesConnectionState.Connected)
                                (if (isEs) "Desconectar" else "Disconnect")
                            else
                                (if (isEs) "Conectar" else "Connect")
                        )
                    }
                }
            }

            // Selector de Modo
            ElevatedCard(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(if (isEs) "Modo del Bridge" else "Bridge Mode", style = MaterialTheme.typography.titleSmall)
                    BridgeMode.entries.forEach { mode ->
                        FilterChip(
                            selected = selectedMode == mode,
                            onClick = {
                                selectedMode = mode
                                selectedProfile = mode.defaultProfile()
                            },
                            label = { Text(mode.title(lang)) }
                        )
                    }
                    Text(selectedMode.subtitle(lang), style = MaterialTheme.typography.bodySmall)

                    if (selectedMode == BridgeMode.INTERPRETER) {
                        var srcExpanded by remember { mutableStateOf(false) }
                        var dstExpanded by remember { mutableStateOf(false) }
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box {
                                OutlinedButton(onClick = { srcExpanded = true }) {
                                    Text(settings.sourceLanguage.label(lang))
                                }
                                DropdownMenu(expanded = srcExpanded, onDismissRequest = { srcExpanded = false }) {
                                    SupportedLanguage.entries.forEach { item ->
                                        DropdownMenuItem(
                                            text = { Text(item.label(lang)) },
                                            onClick = {
                                                settings = settings.copy(sourceLanguage = item)
                                                srcExpanded = false
                                            }
                                        )
                                    }
                                }
                            }
                            Text("→")
                            Box {
                                OutlinedButton(onClick = { dstExpanded = true }) {
                                    Text(settings.targetLanguage.label(lang))
                                }
                                DropdownMenu(expanded = dstExpanded, onDismissRequest = { dstExpanded = false }) {
                                    SupportedLanguage.entries.forEach { item ->
                                        DropdownMenuItem(
                                            text = { Text(item.label(lang)) },
                                            onClick = {
                                                settings = settings.copy(targetLanguage = item)
                                                dstExpanded = false
                                            }
                                        )
                                    }
                                }
                            }
                        }
                        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            InterpreterRouting.entries.forEach { route ->
                                FilterChip(
                                    selected = settings.interpreterRouting == route,
                                    onClick = { settings = settings.copy(interpreterRouting = route) },
                                    label = { Text(route.title(lang)) }
                                )
                            }
                        }
                    }
                }
            }

            // Transcripción en vivo
            ElevatedCard(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
            ) {
                Column(modifier = Modifier.padding(16.dp)) {
                    Text(if (isEs) "Transcripción en Vivo" else "Live Transcript", style = MaterialTheme.typography.titleSmall)
                    Spacer(Modifier.height(8.dp))
                    LazyColumn(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        if (transcripts.isEmpty()) {
                            item {
                                Text(
                                    if (isEs)
                                        "Inicia una sesión Gemini Live para ver la transcripción o traducción aquí."
                                    else
                                        "Start a Gemini Live session to see live transcripts or translations here.",
                                    style = MaterialTheme.typography.bodySmall
                                )
                            }
                        } else {
                            items(transcripts) { entry ->
                                Text(
                                    "${entry.speaker.label}: ${entry.text}",
                                    style = MaterialTheme.typography.bodySmall
                                )
                            }
                        }
                    }
                }
            }

            // Botón principal
            val isActive = geminiState is GeminiSessionState.Active || geminiState is GeminiSessionState.Connecting
            Button(
                onClick = {
                    if (isActive) {
                        audioEngine.stop()
                        geminiClient.disconnect()
                    } else {
                        val hasMic = ContextCompat.checkSelfPermission(
                            context,
                            Manifest.permission.RECORD_AUDIO
                        ) == PackageManager.PERMISSION_GRANTED
                        if (hasMic) {
                            audioEngine.onAudioInput = { geminiClient.sendAudioChunk(it) }
                            geminiClient.onAudioOutput = { audioEngine.enqueueOutputAudio(it) }
                            geminiClient.onInterrupted = { audioEngine.interrupt() }
                            audioEngine.start(settings.interpreterRouting)
                            geminiClient.connect(securePrefs.loadApiKey(), settings, selectedProfile)
                        } else {
                            micPermissionLauncher.launch(Manifest.permission.RECORD_AUDIO)
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth(),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (isActive) MaterialTheme.colorScheme.error else MaterialTheme.colorScheme.primary
                )
            ) {
                Text(
                    if (isActive)
                        (if (isEs) "Detener Gemini Live" else "Stop Gemini Live")
                    else
                        (if (isEs) "Iniciar Gemini Live" else "Start Gemini Live")
                )
            }
        }
    }
}
