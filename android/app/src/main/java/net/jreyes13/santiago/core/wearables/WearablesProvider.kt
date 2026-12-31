package net.jreyes13.santiago.core.wearables

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

sealed interface GlassesConnectionState {
    data object Disconnected : GlassesConnectionState
    data object Connecting : GlassesConnectionState
    data class Connected(val deviceName: String, val batteryPercent: Int?) : GlassesConnectionState
    data class Error(val message: String) : GlassesConnectionState
}

interface WearablesProvider {
    val connectionState: StateFlow<GlassesConnectionState>
    val videoFrames: Flow<ByteArray>

    suspend fun connect()
    suspend fun disconnect()
    suspend fun startVideoStream(fps: Float)
    suspend fun stopVideoStream()
    suspend fun captureHighResPhoto(): ByteArray?
}

class MockWearablesProvider : WearablesProvider {
    private val _connectionState = MutableStateFlow<GlassesConnectionState>(GlassesConnectionState.Disconnected)
    override val connectionState: StateFlow<GlassesConnectionState> = _connectionState.asStateFlow()

    private val _videoFrames = MutableSharedFlow<ByteArray>(extraBufferCapacity = 4)
    override val videoFrames: Flow<ByteArray> = _videoFrames.asSharedFlow()

    private var streamJob: Job? = null
    private val scope = CoroutineScope(Dispatchers.Default)

    override suspend fun connect() {
        _connectionState.value = GlassesConnectionState.Connecting
        delay(500)
        _connectionState.value = GlassesConnectionState.Connected(
            deviceName = "Ray-Ban Meta Gen 2 (Mock)",
            batteryPercent = 88
        )
    }

    override suspend fun disconnect() {
        stopVideoStream()
        _connectionState.value = GlassesConnectionState.Disconnected
    }

    override suspend fun startVideoStream(fps: Float) {
        stopVideoStream()
        val intervalMs = (1000f / fps.coerceAtLeast(0.1f)).toLong().coerceAtLeast(200L)
        streamJob = scope.launch {
            while (isActive) {
                delay(intervalMs)
            }
        }
    }

    override suspend fun stopVideoStream() {
        streamJob?.cancel()
        streamJob = null
    }

    override suspend fun captureHighResPhoto(): ByteArray? = null
}
