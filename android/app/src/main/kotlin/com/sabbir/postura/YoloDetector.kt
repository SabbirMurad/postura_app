package com.sabbir.postura

import android.content.Context
import android.graphics.Bitmap
import android.media.Image
import android.util.Log
import org.tensorflow.lite.Interpreter
import org.tensorflow.lite.gpu.GpuDelegate
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.max
import kotlin.math.min

private const val TAG = "YoloDetector"
private const val INPUT_SIZE = 320
private const val NUM_CANDIDATES = 2100
private const val NUM_CLASSES = 80
private const val PERSON_CLASS = 0
private const val TV_CLASS = 62
private const val LAPTOP_CLASS = 63
private const val CONFIDENCE_THRESHOLD = 0.45f
private const val MONITOR_CONFIDENCE_THRESHOLD = 0.30f
// The zoomed second look on a side photo (see detectZoomed) accepts a screen
// at this confidence, but only where a screen can be: in front of the person
// and above their hips.
private const val ZOOM_SCREEN_THRESHOLD = 0.25f
// Where that screen may be, in torso lengths (shoulder to hip): see detectZoomed.
private const val MAX_AHEAD_OF_WRIST = 2.0f
private const val MAX_ABOVE_EYE = 0.5f
private const val MAX_HEIGHT = 2.2f
// With more than one screen in reach, the one kept is the one nearest the
// person's line of sight: from the eye, forward and this many degrees down,
// the usual resting gaze at a screen.
private const val GAZE_DOWN_DEGREES = 15.0
// Two boxes are the same screen when this share of the smaller one lies
// inside the other (the model sometimes boxes one screen twice).
private const val SAME_SCREEN_OVERLAP = 0.6f
// Working copy of a side photo kept for that check: short side in pixels.
private const val WORKING_SHORT_SIDE = 1080
private const val NMS_IOU_THRESHOLD = 0.45f

private data class RawDetection(
    val classId: Int,
    val confidence: Float,
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
)

/** A monitor's bounding box, as fractions of the frame (0 = left / top edge,
 *  1 = right / bottom edge). The detector stretches the frame to a square, so
 *  these fractions apply directly to the original frame. */
data class MonitorBox(
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
)

/** Where the person sits in a side photo, as fractions of the frame, taken
 *  from the pose on the body side being measured. */
data class SidePoseHint(
    val shoulderX: Float,
    val shoulderY: Float,
    val hipY: Float,
    val wristX: Float,
    val wristY: Float,
    val eyeX: Float,
    val eyeY: Float,
)

/** One monitor / laptop found in a frame; [isLaptop] is the model's label
 *  (laptop vs monitor/TV), which is often wrong for a screen seen side-on. */
data class ScreenDetection(val box: MonitorBox, val confidence: Float, val isLaptop: Boolean)

/** The kind of screen the person said they work on (questionnaire
 *  `screen_setup`), preferred when a photo shows more than one. */
enum class ScreenKind {
    MONITOR, LAPTOP;

    companion object {
        /** laptop -> LAPTOP; laptop + monitor, one or two monitors -> MONITOR
         *  (with a monitor, that is where people look); else null. */
        fun fromScreenSetup(value: String?): ScreenKind? = when (value) {
            "laptop" -> LAPTOP
            "laptop_monitor", "monitor", "two_monitors" -> MONITOR
            else -> null
        }
    }
}

data class YoloResult(
    val personDetected: Boolean,
    val monitorDetected: Boolean,
    val personConfidence: Float?,
    val monitorConfidence: Float?,
    /** Box of the most confident monitor / laptop found, or null if none. */
    val monitorBox: MonitorBox? = null,
    /** Every monitor / laptop found, most confident first. */
    val screens: List<ScreenDetection> = emptyList(),
)

class YoloDetector(context: Context) {
    private val interpreter: Interpreter
    // Owned by this detector; a GPU delegate holds native memory until closed.
    private var gpuDelegate: GpuDelegate? = null

    init {
        val afd = context.assets.openFd("yolov8n_float16.tflite")
        val channel = FileInputStream(afd.fileDescriptor).channel
        val modelBuffer = channel.map(
            java.nio.channels.FileChannel.MapMode.READ_ONLY,
            afd.startOffset,
            afd.declaredLength,
        )
        channel.close()
        afd.close()

        interpreter = try {
            val delegate = GpuDelegate()
            try {
                Interpreter(modelBuffer, Interpreter.Options().apply { addDelegate(delegate) })
                    .also { gpuDelegate = delegate; Log.d(TAG, "YOLO running on GPU delegate") }
            } catch (t: Throwable) {
                delegate.close()
                throw t
            }
        } catch (t: Throwable) {
            Log.w(TAG, "GPU delegate unavailable (${t.message}), falling back to CPU")
            Interpreter(modelBuffer, Interpreter.Options().apply { numThreads = 4 })
        }
    }

    fun detect(image: Image, rotationDegrees: Int): YoloResult =
        run(buildInputTensor(image, rotationDegrees))

    /** Detects on an upright still (e.g. a [thumbnail] of a captured photo). */
    fun detect(bitmap: Bitmap): YoloResult = run(buildInputTensor(bitmap))

    /**
     * A harder look for the screen on a side photo, for when [detect] found
     * none. A side-on monitor or laptop is only a few pixels wide once the
     * whole photo is shrunk to 320 px, so this runs the model on square crops
     * instead: two aimed at the space in front of the person (sized from
     * their torso) and four overlapping ones covering the photo. Each crop is
     * seen 2-3 times larger and without being squeezed.
     *
     * A screen counts from [ZOOM_SCREEN_THRESHOLD] if its box centre is in
     * front of the shoulder and above the hip; that rule rejects the chair
     * parts and legs under the desk the crops otherwise pick up. Tested on
     * 90 side photos from the test server: the screen was found in 78
     * instead of 51, with every box on the screen.
     *
     * Returns the box nearest the person's line of sight (see
     * [pickInLineOfSight]), as fractions of the photo, or null.
     */
    fun detectZoomed(bitmap: Bitmap, hint: SidePoseHint, prefer: ScreenKind? = null): Pair<MonitorBox, Float>? {
        val w = bitmap.width; val h = bitmap.height
        val facing = if (hint.wristX >= hint.shoulderX) 1f else -1f
        val torso = abs(hint.hipY - hint.shoulderY) * h
        if (torso < 8f) return null
        val crops = mutableListOf<IntArray>()
        // Aimed at the desk in front of the person: centred a little past the
        // wrist, half-way between eye and wrist height.
        for (k in floatArrayOf(1.6f, 2.4f)) {
            val s = min(k * torso, min(w, h).toFloat()).toInt()
            if (s < 32) continue
            val cx = hint.wristX * w + facing * 0.35f * s
            val cy = (hint.eyeY + hint.wristY) / 2f * h
            crops.add(intArrayOf(
                (cx - s / 2f).toInt().coerceIn(0, w - s),
                (cy - s / 2f).toInt().coerceIn(0, h - s),
                s,
            ))
        }
        // Four overlapping corners, 3/4 of the short side each.
        val g = (min(w, h) * 0.75f).toInt()
        for (y in intArrayOf(0, h - g)) for (x in intArrayOf(0, w - g)) crops.add(intArrayOf(x, y, g))

        val found = mutableListOf<ScreenDetection>()
        for ((x, y, s) in crops) {
            val crop = Bitmap.createBitmap(bitmap, x, y, s, s)
            val output = Array(1) { Array(84) { FloatArray(NUM_CANDIDATES) } }
            interpreter.run(buildInputTensor(crop), output)
            if (crop !== bitmap) crop.recycle()
            for (d in parseAndNms(output[0], ZOOM_SCREEN_THRESHOLD)) {
                if (d.classId != TV_CLASS && d.classId != LAPTOP_CLASS) continue
                // Back to fractions of the whole photo.
                val box = d.copy(
                    left = (x + d.left * s) / w, top = (y + d.top * s) / h,
                    right = (x + d.right * s) / w, bottom = (y + d.bottom * s) / h,
                )
                val screen = ScreenDetection(
                    MonitorBox(box.left, box.top, box.right, box.bottom), box.confidence,
                    isLaptop = box.classId == LAPTOP_CLASS)
                if (withinReach(screen.box, hint, w.toFloat() / h)) found.add(screen)
            }
        }
        val best = pickInLineOfSight(found, hint, w.toFloat() / h, prefer) ?: return null
        return best.box to best.confidence
    }

    private fun run(input: ByteBuffer): YoloResult {
        val output = Array(1) { Array(84) { FloatArray(NUM_CANDIDATES) } }
        interpreter.run(input, output)
        return buildResult(parseAndNms(output[0]))
    }

    // Stretches the bitmap to 320x320, like the live YUV path does.
    private fun buildInputTensor(bitmap: Bitmap): ByteBuffer {
        val scaled = if (bitmap.width == INPUT_SIZE && bitmap.height == INPUT_SIZE) bitmap
            else Bitmap.createScaledBitmap(bitmap, INPUT_SIZE, INPUT_SIZE, true)
        val pixels = IntArray(INPUT_SIZE * INPUT_SIZE)
        scaled.getPixels(pixels, 0, INPUT_SIZE, 0, 0, INPUT_SIZE, INPUT_SIZE)
        val buf = ByteBuffer
            .allocateDirect(4 * INPUT_SIZE * INPUT_SIZE * 3)
            .order(ByteOrder.nativeOrder())
        for (p in pixels) {
            buf.putFloat(((p shr 16) and 0xFF) / 255f)
            buf.putFloat(((p shr 8) and 0xFF) / 255f)
            buf.putFloat((p and 0xFF) / 255f)
        }
        buf.rewind()
        return buf
    }

    private fun buildInputTensor(image: Image, rotationDegrees: Int): ByteBuffer {
        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]

        val yBuf          = yPlane.buffer
        val uBuf          = uPlane.buffer
        val vBuf          = vPlane.buffer
        val yRowStride    = yPlane.rowStride
        val uvRowStride   = uPlane.rowStride
        val uvPixelStride = uPlane.pixelStride

        val landW = image.width
        val landH = image.height

        val outW = if (rotationDegrees == 90 || rotationDegrees == 270) landH else landW
        val outH = if (rotationDegrees == 90 || rotationDegrees == 270) landW else landH

        val buf = ByteBuffer
            .allocateDirect(4 * INPUT_SIZE * INPUT_SIZE * 3)
            .order(ByteOrder.nativeOrder())

        for (oy in 0 until INPUT_SIZE) {
            for (ox in 0 until INPUT_SIZE) {
                val sx = ox * outW / INPUT_SIZE
                val sy = oy * outH / INPUT_SIZE

                val lx: Int; val ly: Int
                when (rotationDegrees) {
                    90  -> { lx = sy;             ly = landH - 1 - sx }
                    180 -> { lx = landW - 1 - sx; ly = landH - 1 - sy }
                    270 -> { lx = landW - 1 - sy; ly = sx             }
                    else -> { lx = sx;             ly = sy             }
                }

                val lxC = lx.coerceIn(0, landW - 1)
                val lyC = ly.coerceIn(0, landH - 1)

                val yVal  = yBuf.get(lyC * yRowStride + lxC).toInt() and 0xFF
                val uvIdx = (lyC / 2) * uvRowStride + (lxC / 2) * uvPixelStride
                val uVal  = uBuf.get(uvIdx).toInt() and 0xFF
                val vVal  = vBuf.get(uvIdx).toInt() and 0xFF

                val r = (yVal + 1.402f    * (vVal - 128)).coerceIn(0f, 255f) / 255f
                val g = (yVal - 0.344136f * (uVal - 128) - 0.714136f * (vVal - 128)).coerceIn(0f, 255f) / 255f
                val b = (yVal + 1.772f    * (uVal - 128)).coerceIn(0f, 255f) / 255f

                buf.putFloat(r)
                buf.putFloat(g)
                buf.putFloat(b)
            }
        }

        buf.rewind()
        return buf
    }

    /**
     * What the model's box coordinates must be divided by to become fractions
     * of the frame. Some exports of this model give boxes in input pixels
     * (0..320); others, including the TFLite export, give them already as
     * fractions (0..1). Dividing a fraction by 320 again collapses every box
     * into a dot in the top-left corner. That went unnoticed while boxes were
     * only compared with each other, and broke as soon as a box was drawn and
     * stored. The scale is read off the output itself: box centres span the
     * whole frame, so the largest one is near 1 for fractions and near 320 for
     * pixels.
     */
    private fun coordinateDivisor(output84x2100: Array<FloatArray>): Float {
        var largest = 0f
        for (row in 0..1) {
            for (v in output84x2100[row]) if (v > largest) largest = v
        }
        return if (largest <= 2f) 1f else INPUT_SIZE.toFloat()
    }

    private fun parseAndNms(
        output84x2100: Array<FloatArray>,
        screenThreshold: Float = MONITOR_CONFIDENCE_THRESHOLD,
    ): List<RawDetection> {
        val candidates = mutableListOf<RawDetection>()
        val divisor = coordinateDivisor(output84x2100)
        for (i in 0 until NUM_CANDIDATES) {
            var bestId = 0; var bestScore = 0f
            for (c in 0 until NUM_CLASSES) {
                val s = output84x2100[4 + c][i]
                if (s > bestScore) { bestScore = s; bestId = c }
            }
            val threshold = if (bestId == TV_CLASS || bestId == LAPTOP_CLASS)
                screenThreshold else CONFIDENCE_THRESHOLD
            if (bestScore < threshold) continue

            val cx = output84x2100[0][i]; val cy = output84x2100[1][i]
            val w  = output84x2100[2][i]; val h  = output84x2100[3][i]
            candidates.add(
                RawDetection(
                    classId    = bestId,
                    confidence = bestScore,
                    left   = ((cx - w / 2) / divisor).coerceIn(0f, 1f),
                    top    = ((cy - h / 2) / divisor).coerceIn(0f, 1f),
                    right  = ((cx + w / 2) / divisor).coerceIn(0f, 1f),
                    bottom = ((cy + h / 2) / divisor).coerceIn(0f, 1f),
                ),
            )
        }
        return nms(candidates)
    }

    private fun nms(candidates: List<RawDetection>): List<RawDetection> {
        val byClass = candidates.groupBy { it.classId }
        val results = mutableListOf<RawDetection>()
        for ((_, group) in byClass) {
            val sorted = group.sortedByDescending { it.confidence }
            val suppressed = BooleanArray(sorted.size)
            for (i in sorted.indices) {
                if (suppressed[i]) continue
                results.add(sorted[i])
                for (j in i + 1 until sorted.size) {
                    if (!suppressed[j] && iou(sorted[i], sorted[j]) > NMS_IOU_THRESHOLD)
                        suppressed[j] = true
                }
            }
        }
        return results
    }

    private fun iou(a: RawDetection, b: RawDetection): Float {
        val iL = max(a.left, b.left); val iT = max(a.top, b.top)
        val iR = min(a.right, b.right); val iB = min(a.bottom, b.bottom)
        if (iR <= iL || iB <= iT) return 0f
        val inter = (iR - iL) * (iB - iT)
        val aArea = (a.right - a.left) * (a.bottom - a.top)
        val bArea = (b.right - b.left) * (b.bottom - b.top)
        return inter / (aArea + bArea - inter)
    }

    private fun buildResult(detections: List<RawDetection>): YoloResult {
        var hasPerson = false; var hasMonitor = false
        var personConf: Float? = null; var monitorConf: Float? = null
        var monitorBox: MonitorBox? = null
        val screens = mutableListOf<ScreenDetection>()
        for (d in detections) {
            if (d.classId == PERSON_CLASS) {
                hasPerson = true
                if (personConf == null || d.confidence > personConf!!) personConf = d.confidence
            }
            if (d.classId == TV_CLASS || d.classId == LAPTOP_CLASS) {
                hasMonitor = true
                screens.add(ScreenDetection(MonitorBox(d.left, d.top, d.right, d.bottom), d.confidence,
                    isLaptop = d.classId == LAPTOP_CLASS))
                if (monitorConf == null || d.confidence > monitorConf!!) {
                    monitorConf = d.confidence
                    monitorBox = MonitorBox(d.left, d.top, d.right, d.bottom)
                }
            }
        }
        return YoloResult(hasPerson, hasMonitor, personConf, monitorConf, monitorBox,
            screens.sortedByDescending { it.confidence })
    }

    fun dispose() {
        interpreter.close()
        gpuDelegate?.close()
        gpuDelegate = null
    }

    companion object {
        /**
         * The screen this person works at, out of [screens] found on their side
         * photo: of the screens within their reach (see [withinReach]), the one
         * whose centre is nearest their line of sight, a line from the eye
         * forward and [GAZE_DOWN_DEGREES] down. So with two monitors, or a
         * monitor and a laptop, the one in front of the eyes is kept rather
         * than whichever the model was surest of. Boxes on the same screen
         * count once, as the more confident box.
         *
         * A screen behind the person (centre behind the shoulder) is never
         * kept: its height says nothing about their own screen. With screens
         * in front but none within reach, the most confident of those is kept;
         * with none in front, null. Without a pose, the most confident screen.
         *
         * [prefer] is the kind the person said they work on: when screens of
         * both kinds are left, only that kind competes. A lone screen is kept
         * whatever its label, since the model often calls a side-on monitor a
         * laptop. [aspect] is the photo's width / height.
         */
        fun pickInLineOfSight(
            screens: List<ScreenDetection>,
            hint: SidePoseHint?,
            aspect: Float,
            prefer: ScreenKind? = null,
        ): ScreenDetection? {
            fun preferred(list: List<ScreenDetection>): List<ScreenDetection> =
                if (prefer == null) list
                else list.filter { it.isLaptop == (prefer == ScreenKind.LAPTOP) }.ifEmpty { list }
            val byConfidence = screens.sortedByDescending { it.confidence }
            if (byConfidence.isEmpty()) return null
            if (hint == null) return preferred(byConfidence).first()
            val distinct = mutableListOf<ScreenDetection>()
            for (s in byConfidence) {
                if (distinct.none { sameScreen(it.box, s.box) }) distinct.add(s)
            }
            val facing = if (hint.wristX >= hint.shoulderX) 1f else -1f
            val inFront = preferred(
                distinct.filter { ((it.box.left + it.box.right) / 2f - hint.shoulderX) * facing > 0f })
            if (inFront.isEmpty()) return null
            fun offSight(b: MonitorBox): Double {
                val dx = ((b.left + b.right) / 2f - hint.eyeX) * aspect * facing
                val dy = (b.top + b.bottom) / 2f - hint.eyeY
                return abs(Math.toDegrees(atan2(dy.toDouble(), dx.toDouble())) - GAZE_DOWN_DEGREES)
            }
            return inFront.filter { withinReach(it.box, hint, aspect) }
                .minByOrNull { offSight(it.box) } ?: inFront.first()
        }

        /**
         * Whether a screen can be this person's own, in torso lengths
         * (shoulder to hip): centre in front of the shoulder and above the
         * hip, at most [MAX_AHEAD_OF_WRIST] ahead of the wrist, at most
         * [MAX_ABOVE_EYE] above the eye and at most [MAX_HEIGHT] tall. On the
         * test photos real screens were at most 1.4 ahead of the wrist, never
         * above the eyes and at most 1.6 tall. Rejects chair parts under the
         * desk, a colleague's screen further on, a TV high on the wall or a
         * window. [aspect] is the photo's width / height.
         */
        fun withinReach(box: MonitorBox, hint: SidePoseHint, aspect: Float): Boolean {
            val torso = abs(hint.hipY - hint.shoulderY)
            if (torso <= 0f) return false
            val facing = if (hint.wristX >= hint.shoulderX) 1f else -1f
            val cx = (box.left + box.right) / 2f
            val cy = (box.top + box.bottom) / 2f
            if ((cx - hint.shoulderX) * facing <= 0f || cy >= hint.hipY) return false
            val ahead = (cx - hint.wristX) * aspect * facing / torso
            val aboveEye = (hint.eyeY - cy) / torso
            val tall = (box.bottom - box.top) / torso
            return ahead <= MAX_AHEAD_OF_WRIST && aboveEye <= MAX_ABOVE_EYE && tall <= MAX_HEIGHT
        }

        private fun sameScreen(a: MonitorBox, b: MonitorBox): Boolean {
            val iw = min(a.right, b.right) - max(a.left, b.left)
            val ih = min(a.bottom, b.bottom) - max(a.top, b.top)
            if (iw <= 0f || ih <= 0f) return false
            val smaller = min((a.right - a.left) * (a.bottom - a.top), (b.right - b.left) * (b.bottom - b.top))
            return smaller > 0f && iw * ih / smaller > SAME_SCREEN_OVERLAP
        }

        /** A copy of a frame (at most 1080 px on the short side, same shape),
         *  kept until the photos are checked for a monitor after the last
         *  shot. Big enough for [detectZoomed]'s crops to add detail. */
        fun thumbnail(bitmap: Bitmap): Bitmap {
            val short = min(bitmap.width, bitmap.height)
            if (short <= WORKING_SHORT_SIDE) return bitmap.copy(Bitmap.Config.ARGB_8888, false)
            val scale = WORKING_SHORT_SIDE.toFloat() / short
            return Bitmap.createScaledBitmap(
                bitmap, (bitmap.width * scale).toInt(), (bitmap.height * scale).toInt(), true)
        }
    }
}
