package com.example.miss_dairy

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.AudioFormat
import android.content.Context
import java.io.ByteArrayOutputStream
import java.nio.ByteOrder
import kotlin.math.floor

object AudioDecoder {

    fun decodeTo16kMono(context: Context, filePath: String): FloatArray {

        val extractor = MediaExtractor()
        var codec: MediaCodec? = null

        try {
            extractor.setDataSource(filePath)

            var audioTrack = -1

            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME)

                if (mime?.startsWith("audio/") == true) {
                    audioTrack = i
                    break
                }
            }

            require(audioTrack >= 0) { "No audio track found" }

            extractor.selectTrack(audioTrack)

            val format = extractor.getTrackFormat(audioTrack)
            val mime = format.getString(MediaFormat.KEY_MIME)
                ?: error("Audio MIME type missing")

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val output = ByteArrayOutputStream()
            val bufferInfo = MediaCodec.BufferInfo()

            var inputFinished = false
            var outputFinished = false
            var outputFormat: MediaFormat? = null

            while (!outputFinished) {

                if (!inputFinished) {
                    val inputIndex = codec.dequeueInputBuffer(10000)

                    if (inputIndex >= 0) {
                        val inputBuffer = codec.getInputBuffer(inputIndex)!!

                        val size = extractor.readSampleData(inputBuffer, 0)

                        if (size < 0) {
                            codec.queueInputBuffer(
                                inputIndex, 0, 0, 0,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            inputFinished = true
                        } else {
                            codec.queueInputBuffer(
                                inputIndex,
                                0,
                                size,
                                extractor.sampleTime,
                                0
                            )
                            extractor.advance()
                        }
                    }
                }

                when (val outputIndex =
                    codec.dequeueOutputBuffer(bufferInfo, 10000)) {

                    MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        outputFormat = codec.outputFormat
                    }

                    MediaCodec.INFO_TRY_AGAIN_LATER -> Unit

                    else -> {
                        if (outputIndex >= 0) {

                            val buffer = codec.getOutputBuffer(outputIndex)!!

                            if (bufferInfo.size > 0) {
                                val chunk = ByteArray(bufferInfo.size)

                                buffer.position(bufferInfo.offset)
                                buffer.limit(bufferInfo.offset + bufferInfo.size)
                                buffer.get(chunk)

                                output.write(chunk)
                            }

                            if (bufferInfo.flags and
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                                outputFinished = true
                            }

                            codec.releaseOutputBuffer(outputIndex, false)
                        }
                    }
                }
            }

            val decodedFormat = outputFormat ?: codec.outputFormat

            val sampleRate = decodedFormat.getInteger(
                MediaFormat.KEY_SAMPLE_RATE
            )

            val channels = decodedFormat.getInteger(
                MediaFormat.KEY_CHANNEL_COUNT
            )

            val encoding = if (
                decodedFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)
            ) {
                decodedFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else {
                AudioFormat.ENCODING_PCM_16BIT
            }

            val bytes = output.toByteArray()

            val mono = when (encoding) {

                AudioFormat.ENCODING_PCM_16BIT -> {
                    val buffer = java.nio.ByteBuffer.wrap(bytes)
                        .order(ByteOrder.LITTLE_ENDIAN)

                    val samples = FloatArray(bytes.size / 2)

                    for (i in samples.indices) {
                        samples[i] = buffer.short / 32768.0f
                    }

                    downmix(samples, channels)
                }

                AudioFormat.ENCODING_PCM_FLOAT -> {
                    val buffer = java.nio.ByteBuffer.wrap(bytes)
                        .order(ByteOrder.LITTLE_ENDIAN)

                    val samples = FloatArray(bytes.size / 4)

                    for (i in samples.indices) {
                        samples[i] = buffer.float
                    }

                    downmix(samples, channels)
                }

                else -> error("Unsupported decoded PCM encoding: $encoding")
            }

            return resample(mono, sampleRate, 16000)

        } finally {
            try {
                codec?.stop()
            } catch (_: Exception) {}

            codec?.release()
            extractor.release()
        }
    }

    private fun downmix(samples: FloatArray, channels: Int): FloatArray {
        require(channels > 0)
        if (channels == 1) return samples

        val frames = samples.size / channels
        val mono = FloatArray(frames)

        for (i in 0 until frames) {
            var sum = 0f

            for (c in 0 until channels) {
                sum += samples[i * channels + c]
            }

            mono[i] = sum / channels
        }

        return mono
    }

    private fun resample(
        input: FloatArray,
        sourceRate: Int,
        targetRate: Int
    ): FloatArray {

        require(sourceRate > 0)

        if (sourceRate == targetRate) return input

        val outputLength = floor(
            input.size.toDouble() * targetRate / sourceRate
        ).toInt()

        val output = FloatArray(outputLength)

        for (i in output.indices) {
            val position = i.toDouble() * sourceRate / targetRate
            val left = position.toInt()
            val right = minOf(left + 1, input.lastIndex)
            val fraction = (position - left).toFloat()

            output[i] =
                input[left] * (1f - fraction) +
                input[right] * fraction
        }

        return output
    }
}