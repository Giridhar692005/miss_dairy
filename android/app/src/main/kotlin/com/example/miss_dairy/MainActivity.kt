package com.example.miss_dairy

import com.whispercpp.whisper.WhisperContext
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*

class MainActivity : FlutterActivity() {

    private val CHANNEL = "miss_dairy/whisper"

    private var whisperContext: WhisperContext? = null

    private val scope = CoroutineScope(
        SupervisorJob() + Dispatchers.Main
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->

            when (call.method) {

                "initialize" -> {
                    val modelPath = java.io.File(filesDir,"models/ggml-small-q5_1.bin").absolutePath

                    if (modelPath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Model path missing", null)
                        return@setMethodCallHandler
                    }

                    scope.launch {
                        try {
                            whisperContext?.let {
                                withContext(Dispatchers.IO) {
                                    it.release()
                                }
                            }

                            whisperContext = withContext(Dispatchers.IO) {
                                WhisperContext.createContextFromFile(modelPath)
                            }

                            result.success("Whisper initialized")
                        } catch (e: Exception) {
                            result.error("INIT_FAILED", e.message, null)
                        }
                    }
                }

                "transcribePcm" -> {
                    val samples = call.argument<FloatArray>("samples")

                    if (samples == null || samples.isEmpty()) {
                        result.error("INVALID_AUDIO", "Audio samples missing", null)
                        return@setMethodCallHandler
                    }

                    val context = whisperContext

                    if (context == null) {
                        result.error("NOT_INITIALIZED", "Initialize Whisper first", null)
                        return@setMethodCallHandler
                    }

                    scope.launch {
                        try {
                            val transcript = withContext(Dispatchers.IO) {
                                context.transcribeData(samples)
                            }

                            result.success(transcript)
                        } catch (e: Exception) {
                            result.error("TRANSCRIPTION_FAILED", e.message, null)
                        }
                    }
                }
                "transcribeFile" -> {

    val audioPath = call.argument<String>("audioPath")

    if (audioPath.isNullOrBlank()) {
        result.error("INVALID_PATH", "Audio path missing", null)
        return@setMethodCallHandler
    }

    val context = whisperContext

    if (context == null) {
        result.error("NOT_INITIALIZED", "Initialize Whisper first", null)
        return@setMethodCallHandler
    }

    scope.launch {
        try {
            val transcript = withContext(Dispatchers.IO) {

                val samples = AudioDecoder.decodeTo16kMono(
                    this@MainActivity,
                    audioPath
                )

                context.transcribeData(samples)
            }

            result.success(transcript)

        } catch (e: Exception) {
            result.error("TRANSCRIPTION_FAILED", e.message, null)
        }
    }
}
                "release" -> {
                    scope.launch {
                        try {
                            whisperContext?.let {
                                withContext(Dispatchers.IO) {
                                    it.release()
                                }
                            }

                            whisperContext = null
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("RELEASE_FAILED", e.message, null)
                        }
                    }
                }
               
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        scope.cancel()
        super.onDestroy()
    }
}