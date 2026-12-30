import Foundation
import CoreVideo
import UIKit

private let TAG = "YoloDetector"
private let INPUT_SIZE = 320
private let NUM_CANDIDATES = 2100
private let NUM_CLASSES = 80
private let PERSON_CLASS = 0
private let TV_CLASS = 62
private let LAPTOP_CLASS = 63
private let CONFIDENCE_THRESHOLD: Float = 0.45
private let MONITOR_CONFIDENCE_THRESHOLD: Float = 0.30
// The zoomed second look on a side photo (see detectZoomed) accepts a screen
// at this confidence, but only where a screen can be: in front of the person
// and above their hips.
private let ZOOM_SCREEN_THRESHOLD: Float = 0.25
// Where that screen may be, in torso lengths (shoulder to hip): see detectZoomed.
private let MAX_AHEAD_OF_WRIST: Float = 2.0
private let MAX_ABOVE_EYE: Float = 0.5
private let MAX_HEIGHT: Float = 2.2
// With more than one screen in reach, the one kept is the one nearest the
// person's line of sight: from the eye, forward and this many degrees down,
// the usual resting gaze at a screen.
private let GAZE_DOWN_DEGREES: Float = 15
// Two boxes are the same screen when this share of the smaller one lies
// inside the other (the model sometimes boxes one screen twice).
private let SAME_SCREEN_OVERLAP: Float = 0.6
// Working copy of a side photo kept for that check: short side in pixels.
private let WORKING_SHORT_SIDE: CGFloat = 1080
private let NMS_IOU_THRESHOLD: Float = 0.45

private struct RawDetection {
    let classId: Int
    let confidence: Float
    let left: Float
    let top: Float
    let right: Float
    let bottom: Float
}

/// A monitor's bounding box, as fractions of the frame (0 = left / top edge,
/// 1 = right / bottom edge). The detector stretches the frame to a square, so
/// these fractions apply directly to the original frame.
struct MonitorBox {
    let left: Float
    let top: Float
    let right: Float
    let bottom: Float
}

/// Where the person sits in a side photo, as fractions of the frame, taken
/// from the pose on the body side being measured.
struct SidePoseHint {
    let shoulderX: Float
    let shoulderY: Float
    let hipY: Float
    let wristX: Float
    let wristY: Float
    let eyeX: Float
    let eyeY: Float
}

/// One monitor / laptop found in a frame; `isLaptop` is the model's label
/// (laptop vs monitor/TV), which is often wrong for a screen seen side-on.
struct ScreenDetection {
    let box: MonitorBox
    let confidence: Float
    let isLaptop: Bool
}

/// The kind of screen the person said they work on (questionnaire
/// `screen_setup`), preferred when a photo shows more than one.
enum ScreenKind {
    case monitor, laptop

    /// laptop -> .laptop; laptop + monitor, one or two monitors -> .monitor
    /// (with a monitor, that is where people look); else nil.
    static func fromScreenSetup(_ value: String?) -> ScreenKind? {
        switch value {
        case "laptop": return .laptop
        case "laptop_monitor", "monitor", "two_monitors": return .monitor
        default: return nil
        }
    }
}

struct YoloResult {
    let personDetected: Bool
    var monitorDetected: Bool
    let personConfidence: Float?
    var monitorConfidence: Float?
    /// Box of the most confident monitor / laptop found, or nil if none.
    var monitorBox: MonitorBox? = nil
    /// Every monitor / laptop found, most confident first.
    var screens: [ScreenDetection] = []
}

/// YOLOv8n person/monitor detector. Port of the Kotlin `YoloDetector`, running the
/// same `yolov8n_float16.tflite` through the TensorFlow Lite C API.
///
/// This calls the C API (declared in `TFLiteCAPI.h`, imported via the bridging
/// header) instead of the `TensorFlowLiteSwift` pod: MediaPipeTasksVision already
/// statically links a full copy of the TFLite C API to run
/// `pose_landmarker_full.task`, and linking a second copy via TensorFlowLiteSwift
/// produces duplicate-symbol linker errors. Calling the C API directly binds to
/// the copy MediaPipe already provides.
///
/// Unlike Android (which receives a rotated YUV `Image` and de-rotates while
/// sampling), the iOS pipeline hands this an already-upright BGRA `CVPixelBuffer`,
/// so the input tensor is sampled directly with no rotation branches.
final class YoloDetector {

    private let model: OpaquePointer
    private let options: OpaquePointer
    private let interpreter: OpaquePointer

    init?() {
        guard let modelPath = Bundle.main.path(forResource: "yolov8n_float16", ofType: "tflite") else {
            NSLog("\(TAG): model yolov8n_float16.tflite not found in bundle")
            return nil
        }
        guard let model = TfLiteModelCreateFromFile(modelPath) else {
            NSLog("\(TAG): failed to load model")
            return nil
        }
        guard let options = TfLiteInterpreterOptionsCreate() else {
            TfLiteModelDelete(model)
            return nil
        }
        TfLiteInterpreterOptionsSetNumThreads(options, 4)
        guard let interpreter = TfLiteInterpreterCreate(model, options) else {
            TfLiteInterpreterOptionsDelete(options)
            TfLiteModelDelete(model)
            return nil
        }
        guard TfLiteInterpreterAllocateTensors(interpreter) == 0 else {
            NSLog("\(TAG): failed to allocate tensors")
            TfLiteInterpreterDelete(interpreter)
            TfLiteInterpreterOptionsDelete(options)
            TfLiteModelDelete(model)
            return nil
        }
        self.model = model
        self.options = options
        self.interpreter = interpreter
    }

    deinit {
        TfLiteInterpreterDelete(interpreter)
        TfLiteInterpreterOptionsDelete(options)
        TfLiteModelDelete(model)
    }

    /// Detects on an upright still (e.g. a `thumbnail` of a captured photo).
    /// Nil when the image can't be converted.
    func detect(image: UIImage) -> YoloResult? {
        guard let pb = YoloDetector.pixelBuffer(from: image) else { return nil }
        return detect(pixelBuffer: pb)
    }

    /// A harder look for the screen on a side photo, for when `detect` found
    /// none. A side-on monitor or laptop is only a few pixels wide once the
    /// whole photo is shrunk to 320 px, so this runs the model on square crops
    /// instead: two aimed at the space in front of the person (sized from
    /// their torso) and four overlapping ones covering the photo. Each crop is
    /// seen 2-3 times larger and without being squeezed.
    ///
    /// A screen counts from `ZOOM_SCREEN_THRESHOLD` if its box centre is in
    /// front of the shoulder and above the hip; that rule rejects the chair
    /// parts and legs under the desk the crops otherwise pick up. Same as the
    /// Kotlin `YoloDetector.detectZoomed`.
    ///
    /// Returns the box nearest the person's line of sight (see
    /// `pickInLineOfSight`), as fractions of the photo, and its confidence,
    /// or nil.
    func detectZoomed(image: UIImage, hint: SidePoseHint,
                      prefer: ScreenKind? = nil) -> (MonitorBox, Float)? {
        guard let cg = image.cgImage else { return nil }
        let w = cg.width, h = cg.height
        let facing: Float = hint.wristX >= hint.shoulderX ? 1 : -1
        let torso = abs(hint.hipY - hint.shoulderY) * Float(h)
        if torso < 8 { return nil }
        var crops: [(Int, Int, Int)] = []
        // Aimed at the desk in front of the person: centred a little past the
        // wrist, half-way between eye and wrist height.
        for k: Float in [1.6, 2.4] {
            let s = Int(min(k * torso, Float(min(w, h))))
            if s < 32 { continue }
            let cx = hint.wristX * Float(w) + facing * 0.35 * Float(s)
            let cy = (hint.eyeY + hint.wristY) / 2 * Float(h)
            crops.append((min(max(Int(cx - Float(s) / 2), 0), w - s),
                          min(max(Int(cy - Float(s) / 2), 0), h - s), s))
        }
        // Four overlapping corners, 3/4 of the short side each.
        let g = Int(Float(min(w, h)) * 0.75)
        for y in [0, h - g] { for x in [0, w - g] { crops.append((x, y, g)) } }

        let aspect = Float(w) / Float(h)
        var inReach: [ScreenDetection] = []
        for (x, y, s) in crops {
            guard let piece = cg.cropping(to: CGRect(x: x, y: y, width: s, height: s)),
                  let pb = YoloDetector.pixelBuffer(from: UIImage(cgImage: piece)),
                  let found = detections(pixelBuffer: pb, screenThreshold: ZOOM_SCREEN_THRESHOLD)
            else { continue }
            for d in found where d.classId == TV_CLASS || d.classId == LAPTOP_CLASS {
                // Back to fractions of the whole photo.
                let box = MonitorBox(
                    left: (Float(x) + d.left * Float(s)) / Float(w),
                    top: (Float(y) + d.top * Float(s)) / Float(h),
                    right: (Float(x) + d.right * Float(s)) / Float(w),
                    bottom: (Float(y) + d.bottom * Float(s)) / Float(h))
                if YoloDetector.withinReach(box, hint: hint, aspect: aspect) {
                    inReach.append(ScreenDetection(box: box, confidence: d.confidence,
                                                   isLaptop: d.classId == LAPTOP_CLASS))
                }
            }
        }
        guard let best = YoloDetector.pickInLineOfSight(inReach, hint: hint, aspect: aspect,
                                                        prefer: prefer) else { return nil }
        return (best.box, best.confidence)
    }

    /// The screen this person works at, out of `screens` found on their side
    /// photo: of the screens within their reach (see `withinReach`), the one
    /// whose centre is nearest their line of sight, a line from the eye
    /// forward and `GAZE_DOWN_DEGREES` down. So with two monitors, or a
    /// monitor and a laptop, the one in front of the eyes is kept rather than
    /// whichever the model was surest of. Boxes on the same screen count
    /// once, as the more confident box.
    ///
    /// A screen behind the person (centre behind the shoulder) is never kept:
    /// its height says nothing about their own screen. With screens in front
    /// but none within reach, the most confident of those is kept; with none
    /// in front, nil. Without a pose, the most confident screen.
    ///
    /// `prefer` is the kind the person said they work on: when screens of both
    /// kinds are left, only that kind competes. A lone screen is kept whatever
    /// its label, since the model often calls a side-on monitor a laptop.
    /// `aspect` is the photo's width / height. Same as the Kotlin
    /// `YoloDetector.pickInLineOfSight`.
    static func pickInLineOfSight(_ screens: [ScreenDetection], hint: SidePoseHint?,
                                  aspect: Float,
                                  prefer: ScreenKind? = nil) -> ScreenDetection? {
        func preferred(_ list: [ScreenDetection]) -> [ScreenDetection] {
            guard let prefer = prefer else { return list }
            let kind = list.filter { $0.isLaptop == (prefer == .laptop) }
            return kind.isEmpty ? list : kind
        }
        let byConfidence = screens.sorted { $0.confidence > $1.confidence }
        if byConfidence.isEmpty { return nil }
        guard let hint = hint else { return preferred(byConfidence).first }
        var distinct: [ScreenDetection] = []
        for s in byConfidence where !distinct.contains(where: { sameScreen($0.box, s.box) }) {
            distinct.append(s)
        }
        let facing: Float = hint.wristX >= hint.shoulderX ? 1 : -1
        let inFront = preferred(
            distinct.filter { (($0.box.left + $0.box.right) / 2 - hint.shoulderX) * facing > 0 })
        guard let mostConfidentInFront = inFront.first else { return nil }
        func offSight(_ b: MonitorBox) -> Float {
            let dx = ((b.left + b.right) / 2 - hint.eyeX) * aspect * facing
            let dy = (b.top + b.bottom) / 2 - hint.eyeY
            return abs(atan2(dy, dx) * 180 / Float.pi - GAZE_DOWN_DEGREES)
        }
        return inFront.filter { withinReach($0.box, hint: hint, aspect: aspect) }
            .min { offSight($0.box) < offSight($1.box) } ?? mostConfidentInFront
    }

    /// Whether a screen can be this person's own, in torso lengths (shoulder
    /// to hip): centre in front of the shoulder and above the hip, at most
    /// `MAX_AHEAD_OF_WRIST` ahead of the wrist, at most `MAX_ABOVE_EYE` above
    /// the eye and at most `MAX_HEIGHT` tall. On the test photos real screens
    /// were at most 1.4 ahead of the wrist, never above the eyes and at most
    /// 1.6 tall. Rejects chair parts under the desk, a colleague's screen
    /// further on, a TV high on the wall or a window. `aspect` is the photo's
    /// width / height.
    static func withinReach(_ box: MonitorBox, hint: SidePoseHint, aspect: Float) -> Bool {
        let torso = abs(hint.hipY - hint.shoulderY)
        if torso <= 0 { return false }
        let facing: Float = hint.wristX >= hint.shoulderX ? 1 : -1
        let cx = (box.left + box.right) / 2
        let cy = (box.top + box.bottom) / 2
        if (cx - hint.shoulderX) * facing <= 0 || cy >= hint.hipY { return false }
        let ahead = (cx - hint.wristX) * aspect * facing / torso
        let aboveEye = (hint.eyeY - cy) / torso
        let tall = (box.bottom - box.top) / torso
        return ahead <= MAX_AHEAD_OF_WRIST && aboveEye <= MAX_ABOVE_EYE && tall <= MAX_HEIGHT
    }

    private static func sameScreen(_ a: MonitorBox, _ b: MonitorBox) -> Bool {
        let iw = min(a.right, b.right) - max(a.left, b.left)
        let ih = min(a.bottom, b.bottom) - max(a.top, b.top)
        if iw <= 0 || ih <= 0 { return false }
        let smaller = min((a.right - a.left) * (a.bottom - a.top), (b.right - b.left) * (b.bottom - b.top))
        return smaller > 0 && iw * ih / smaller > SAME_SCREEN_OVERLAP
    }

    /// A copy of a frame (at most 1080 px on the short side, same shape),
    /// kept until the photos are checked for a monitor after the last shot.
    /// Big enough for `detectZoomed`'s crops to add detail.
    static func thumbnail(_ image: UIImage) -> UIImage {
        let short = min(image.size.width, image.size.height)
        let scale = short > WORKING_SHORT_SIDE ? WORKING_SHORT_SIDE / short : 1
        let size = CGSize(width: (image.size.width * scale).rounded(),
                          height: (image.size.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    // Stretches the image into a 320x320 BGRA buffer, like the live path.
    private static func pixelBuffer(from image: UIImage) -> CVPixelBuffer? {
        guard let cg = image.cgImage else { return nil }
        var pb: CVPixelBuffer?
        let attrs = [kCVPixelBufferCGImageCompatibilityKey: true,
                     kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary
        guard CVPixelBufferCreate(kCFAllocatorDefault, INPUT_SIZE, INPUT_SIZE,
                                  kCVPixelFormatType_32BGRA, attrs, &pb) == kCVReturnSuccess,
              let buffer = pb else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer), width: INPUT_SIZE, height: INPUT_SIZE,
            bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue) else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: INPUT_SIZE, height: INPUT_SIZE))
        return buffer
    }

    func detect(pixelBuffer: CVPixelBuffer) -> YoloResult {
        guard let found = detections(pixelBuffer: pixelBuffer,
                                     screenThreshold: MONITOR_CONFIDENCE_THRESHOLD) else {
            return YoloResult(personDetected: false, monitorDetected: false,
                              personConfidence: nil, monitorConfidence: nil)
        }
        return buildResult(found)
    }

    /// Runs the model once; nil if inference fails.
    private func detections(pixelBuffer: CVPixelBuffer, screenThreshold: Float) -> [RawDetection]? {
        guard let inputTensor = TfLiteInterpreterGetInputTensor(interpreter, 0) else {
            return nil
        }
        var input = buildInputTensor(pixelBuffer)
        let inputCopyStatus = input.withUnsafeMutableBufferPointer { buf in
            TfLiteTensorCopyFromBuffer(inputTensor, buf.baseAddress, buf.count * MemoryLayout<Float>.stride)
        }
        guard inputCopyStatus == 0, TfLiteInterpreterInvoke(interpreter) == 0,
              let outputTensor = TfLiteInterpreterGetOutputTensor(interpreter, 0) else {
            NSLog("\(TAG): inference failed")
            return nil
        }

        let byteSize = TfLiteTensorByteSize(outputTensor)
        var floats = [Float](repeating: 0, count: byteSize / MemoryLayout<Float>.stride)
        let outputCopyStatus = floats.withUnsafeMutableBufferPointer { buf in
            TfLiteTensorCopyToBuffer(outputTensor, buf.baseAddress, byteSize)
        }
        // parseAndNms indexes the output as [84][2100]; a differently shaped
        // model must not read out of bounds.
        guard outputCopyStatus == 0, floats.count >= (4 + NUM_CLASSES) * NUM_CANDIDATES else {
            NSLog("\(TAG): failed to read output tensor")
            return nil
        }
        return parseAndNms(floats, screenThreshold: screenThreshold)
    }

    // Samples the upright BGRA buffer into a [1,320,320,3] float tensor (RGB, 0–1).
    private func buildInputTensor(_ pb: CVPixelBuffer) -> [Float] {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }

        let outW = CVPixelBufferGetWidth(pb)
        let outH = CVPixelBufferGetHeight(pb)
        let rowStride = CVPixelBufferGetBytesPerRow(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else {
            return [Float](repeating: 0, count: INPUT_SIZE * INPUT_SIZE * 3)
        }
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var buf = [Float](repeating: 0, count: INPUT_SIZE * INPUT_SIZE * 3)
        var w = 0
        for oy in 0..<INPUT_SIZE {
            let sy = oy * outH / INPUT_SIZE
            for ox in 0..<INPUT_SIZE {
                let sx = ox * outW / INPUT_SIZE
                let p = sy * rowStride + sx * 4   // BGRA
                let b = Float(ptr[p + 0]) / 255
                let g = Float(ptr[p + 1]) / 255
                let r = Float(ptr[p + 2]) / 255
                buf[w + 0] = r
                buf[w + 1] = g
                buf[w + 2] = b
                w += 3
            }
        }
        return buf
    }

    /// What the model's box coordinates must be divided by to become fractions
    /// of the frame. Some exports of this model give boxes in input pixels
    /// (0..320); others give them already as fractions (0..1). Dividing a
    /// fraction by 320 again collapses every box into a dot in the top-left
    /// corner. That went unnoticed while boxes were only compared with each
    /// other, and broke as soon as a box was drawn and stored. The scale is read
    /// off the output itself: box centres span the whole frame, so the largest
    /// one is near 1 for fractions and near 320 for pixels.
    private func coordinateDivisor(_ out: [Float]) -> Float {
        var largest: Float = 0
        for k in 0..<(2 * NUM_CANDIDATES) where out[k] > largest { largest = out[k] }
        return largest <= 2 ? 1 : Float(INPUT_SIZE)
    }

    private func parseAndNms(_ out: [Float], screenThreshold: Float) -> [RawDetection] {
        // out is flat [1,84,2100]; value at logical [c][i] == out[c * NUM_CANDIDATES + i]
        var candidates: [RawDetection] = []
        let divisor = coordinateDivisor(out)
        candidates.reserveCapacity(64)
        for i in 0..<NUM_CANDIDATES {
            var bestId = 0
            var bestScore: Float = 0
            for c in 0..<NUM_CLASSES {
                let s = out[(4 + c) * NUM_CANDIDATES + i]
                if s > bestScore { bestScore = s; bestId = c }
            }
            let threshold = (bestId == TV_CLASS || bestId == LAPTOP_CLASS)
                ? screenThreshold : CONFIDENCE_THRESHOLD
            if bestScore < threshold { continue }

            let cx = out[0 * NUM_CANDIDATES + i]
            let cy = out[1 * NUM_CANDIDATES + i]
            let bw = out[2 * NUM_CANDIDATES + i]
            let bh = out[3 * NUM_CANDIDATES + i]
            candidates.append(RawDetection(
                classId: bestId,
                confidence: bestScore,
                left: clamp01((cx - bw / 2) / divisor),
                top: clamp01((cy - bh / 2) / divisor),
                right: clamp01((cx + bw / 2) / divisor),
                bottom: clamp01((cy + bh / 2) / divisor)
            ))
        }
        return nms(candidates)
    }

    private func nms(_ candidates: [RawDetection]) -> [RawDetection] {
        let byClass = Dictionary(grouping: candidates, by: { $0.classId })
        var results: [RawDetection] = []
        for (_, group) in byClass {
            let sorted = group.sorted { $0.confidence > $1.confidence }
            var suppressed = [Bool](repeating: false, count: sorted.count)
            for i in sorted.indices {
                if suppressed[i] { continue }
                results.append(sorted[i])
                var j = i + 1
                while j < sorted.count {
                    if !suppressed[j] && iou(sorted[i], sorted[j]) > NMS_IOU_THRESHOLD {
                        suppressed[j] = true
                    }
                    j += 1
                }
            }
        }
        return results
    }

    private func iou(_ a: RawDetection, _ b: RawDetection) -> Float {
        let iL = max(a.left, b.left), iT = max(a.top, b.top)
        let iR = min(a.right, b.right), iB = min(a.bottom, b.bottom)
        if iR <= iL || iB <= iT { return 0 }
        let inter = (iR - iL) * (iB - iT)
        let aArea = (a.right - a.left) * (a.bottom - a.top)
        let bArea = (b.right - b.left) * (b.bottom - b.top)
        return inter / (aArea + bArea - inter)
    }

    private func buildResult(_ detections: [RawDetection]) -> YoloResult {
        var hasPerson = false, hasMonitor = false
        var personConf: Float?
        var monitorConf: Float?
        var monitorBox: MonitorBox?
        var screens: [ScreenDetection] = []
        for d in detections {
            if d.classId == PERSON_CLASS {
                hasPerson = true
                if personConf == nil || d.confidence > personConf! { personConf = d.confidence }
            }
            if d.classId == TV_CLASS || d.classId == LAPTOP_CLASS {
                hasMonitor = true
                screens.append(ScreenDetection(
                    box: MonitorBox(left: d.left, top: d.top, right: d.right, bottom: d.bottom),
                    confidence: d.confidence, isLaptop: d.classId == LAPTOP_CLASS))
                if monitorConf == nil || d.confidence > monitorConf! {
                    monitorConf = d.confidence
                    monitorBox = MonitorBox(left: d.left, top: d.top, right: d.right, bottom: d.bottom)
                }
            }
        }
        return YoloResult(personDetected: hasPerson, monitorDetected: hasMonitor,
                          personConfidence: personConf, monitorConfidence: monitorConf,
                          monitorBox: monitorBox,
                          screens: screens.sorted { $0.confidence > $1.confidence })
    }

    private func clamp01(_ v: Float) -> Float { min(max(v, 0), 1) }
}
