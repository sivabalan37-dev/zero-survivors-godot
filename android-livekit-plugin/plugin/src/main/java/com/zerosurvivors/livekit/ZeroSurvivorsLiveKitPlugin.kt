package com.zerosurvivors.livekit

import android.util.Log
import io.livekit.android.LiveKit
import io.livekit.android.room.Room
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Minimal Godot 4.3 Android v2 bridge for LiveKit squad voice.
 *
 * Connecting never enables the microphone. GDScript must obtain explicit
 * player consent and Android RECORD_AUDIO permission before enabling it.
 */
class ZeroSurvivorsLiveKitPlugin(godot: Godot) : GodotPlugin(godot) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    @Volatile private var room: Room? = null
    @Volatile private var state = "disconnected"
    @Volatile private var microphoneEnabled = false

    override fun getPluginName(): String = BuildConfig.GODOT_PLUGIN_NAME

    @UsedByGodot
    fun getState(): String = state

    @UsedByGodot
    fun isMicrophoneEnabled(): Boolean = microphoneEnabled

    /**
     * Connects with a short-lived token obtained from the authenticated game
     * Worker. This method intentionally leaves the microphone disabled.
     */
    @UsedByGodot
    fun connectToRoom(serverUrl: String, accessToken: String): Boolean {
        if (state == "connecting" || state == "connected_muted" || state == "connected_unmuted") {
            return false
        }
        if (!serverUrl.startsWith("wss://") || accessToken.isBlank()) {
            state = "error:invalid_join_grant"
            return false
        }

        state = "connecting"
        scope.launch {
            var candidate: Room? = null
            try {
                val appContext = activity?.applicationContext ?: run {
                    state = "error:activity_unavailable"
                    return@launch
                }
                candidate = LiveKit.create(appContext)
                candidate.connect(serverUrl, accessToken)
                candidate.localParticipant.setMicrophoneEnabled(false)
                room = candidate
                microphoneEnabled = false
                state = "connected_muted"
            } catch (error: Exception) {
                try {
                    candidate?.disconnect()
                } catch (_: Exception) {
                    // Best-effort cleanup after a failed connection.
                }
                room = null
                microphoneEnabled = false
                state = "error:connection_failed"
                Log.w("ZeroSurvivorsVoice", "LiveKit connection failed", error)
            }
        }
        return true
    }

    /** Call only after the player explicitly opts in and RECORD_AUDIO is granted. */
    @UsedByGodot
    fun setMicrophoneEnabled(enabled: Boolean): Boolean {
        val activeRoom = room ?: return false
        if (state != "connected_muted" && state != "connected_unmuted") {
            return false
        }
        scope.launch {
            try {
                activeRoom.localParticipant.setMicrophoneEnabled(enabled)
                microphoneEnabled = enabled
                state = if (enabled) "connected_unmuted" else "connected_muted"
            } catch (error: Exception) {
                microphoneEnabled = false
                state = "error:microphone_update_failed"
                Log.w("ZeroSurvivorsVoice", "Microphone state update failed", error)
            }
        }
        return true
    }

    @UsedByGodot
    fun disconnectFromRoom(): Boolean {
        val activeRoom = room ?: run {
            state = "disconnected"
            microphoneEnabled = false
            return true
        }
        state = "disconnecting"
        scope.launch {
            try {
                activeRoom.localParticipant.setMicrophoneEnabled(false)
                activeRoom.disconnect()
            } catch (error: Exception) {
                Log.w("ZeroSurvivorsVoice", "LiveKit disconnect reported an error", error)
            } finally {
                room = null
                microphoneEnabled = false
                state = "disconnected"
            }
        }
        return true
    }

    override fun onMainDestroy() {
        scope.launch {
            try {
                room?.localParticipant?.setMicrophoneEnabled(false)
                room?.disconnect()
            } catch (_: Exception) {
                // Best-effort audio shutdown when the host is destroyed.
            } finally {
                room = null
                microphoneEnabled = false
                state = "disconnected"
                scope.cancel()
            }
        }
    }
}
