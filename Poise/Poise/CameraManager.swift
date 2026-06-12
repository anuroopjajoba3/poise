import AVFoundation
import Vision
import CoreML
import SwiftUI
import Combine

// MARK: - Exercise Classes
let coreMLClasses = ["bicep_curl", "deadlift", "general_workout", "pushup", "yoga"]
let classDisplayNames: [String: String] = [
    "bicep_curl":      "Bicep Curl",
    "deadlift":        "Deadlift",
    "general_workout": "Workout",
    "pushup":          "Push Up",
    "yoga":            "Yoga",
]

// MARK: - Real-time Coaching Engine
struct CoachingEngine {
    static func feedback(exercise: String, elbow: Int, shoulder: Int, hip: Int, repStage: String) -> (isGoodForm: Bool, message: String) {
        switch exercise {
        case "pushup":
            if hip < 155 { return (false, "Raise your hips — keep your body in a straight line") }
            else if hip > 190 { return (false, "Lower your hips — body should be flat like a plank") }
            else if elbow > 160 && repStage == "down" { return (false, "Lower your chest — full range of motion") }
            else if shoulder > 65 { return (false, "Bring your elbows closer to your body, 45 degrees") }
            else if elbow < 85 && repStage == "down" { return (true, "Great depth — now push back up!") }
            else { return (true, "Perfect push up form, keep going!") }
        case "bicep_curl":
            if shoulder > 35 { return (false, "Stop swinging — pin your elbows to your sides") }
            else if elbow > 155 && repStage == "up" { return (false, "Curl all the way up, squeeze at the top") }
            else if elbow < 40 && repStage == "down" { return (true, "Perfect squeeze at the top!") }
            else if elbow > 150 && repStage == "down" { return (true, "Good — now curl it up, control the movement") }
            else { return (true, "Great form, keep those elbows tucked in!") }
        case "deadlift":
            if hip < 110 { return (false, "Keep your back straighter — hinge at the hips") }
            else if shoulder > 30 { return (false, "Keep your arms straight, don't bend the elbows") }
            else if hip > 160 && repStage == "down" { return (false, "Hinge more at the hips, push them back") }
            else { return (true, "Strong deadlift form!") }
        case "yoga":
            if shoulder > 25 { return (false, "Level your shoulders, open your chest") }
            else if hip < 150 { return (false, "Lengthen your spine, breathe into the stretch") }
            else { return (true, "Beautiful pose — breathe and hold steady") }
        default:
            if hip < 150 { return (false, "Keep your posture tall, engage your core") }
            else { return (true, "Looking good — keep it up!") }
        }
    }

    static func shouldCountRep(exercise: String, elbow: Int, hip: Int, stage: String) -> (newStage: String, counted: Bool) {
        switch exercise {
        case "pushup":
            if elbow > 155 && stage == "down" { return ("up", false) }
            if elbow < 90 && stage == "up"    { return ("down", true) }
        case "bicep_curl":
            if elbow > 155 && stage == "up"   { return ("down", false) }
            if elbow < 60 && stage == "down"  { return ("up", true) }
        case "deadlift":
            if hip < 110 && stage == "up"     { return ("down", false) }
            if hip > 160 && stage == "down"   { return ("up", true) }
        case "yoga":
            return (stage, false)
        default:
            if elbow > 155 && stage == "down" { return ("up", false) }
            if elbow < 70 && stage == "up"    { return ("down", true) }
        }
        return (stage, false)
    }
}

// MARK: - Pose Result
struct PoseResult {
    var exercise: String = "general_workout"
    var displayName: String = "Detecting..."
    var confidence: Double = 0.0
    var isGoodForm: Bool = true
    var feedback: String = "Get into position"
    var elbowAngle: Int = 90
    var shoulderAngle: Int = 0
    var hipAngle: Int = 0
    var reps: Int = 0
    var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    var imageSize: CGSize = CGSize(width: 720, height: 1280)   // for overlay alignment
    var bodyVisible: Bool = false
}

// MARK: - Camera Manager
class CameraManager: NSObject, ObservableObject {
    @Published var poseResult = PoseResult()
    @Published var isRunning = false

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "com.poise.camera", qos: .userInteractive)
    private var classifier: PoseClassifier?

    // Rep state
    private var repStage = "up"
    private var repCount = 0

    // Voice coaching
    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenMessage = ""
    private var lastSpeakTime: Date = Date(timeIntervalSince1970: 0)
    private let minSpeakInterval: TimeInterval = 3.5

    // Smoothing state
    private var predictionHistory: [(label: String, conf: Double)] = []
    private var stableExercise = "general_workout"
    private var stableConfidence = 0.0
    private var smoothElbow = 160.0
    private var smoothShoulder = 10.0
    private var smoothHip = 175.0
    private var lastFeedback = "Get into position"
    private var lastFeedbackIsGood = true
    private var lastFeedbackChange = Date.distantPast
    private var currentImageSize = CGSize(width: 720, height: 1280)

    override init() {
        super.init()
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            print("❌ Audio session setup failed: \(error)")
        }
        loadModel()
        setupSession()
    }

    private func loadModel() {
        do {
            let config = MLModelConfiguration()
            config.computeUnits = .all
            classifier = try PoseClassifier(configuration: config)
            print("✅ PoseClassifier loaded")
        } catch {
            print("❌ Model load failed: \(error)")
        }
    }

    private func setupSession() {
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration(); return
        }
        session.addInput(input)
        videoOutput.setSampleBufferDelegate(self, queue: queue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }

        // FIX #2a: rotate the buffer to portrait so Vision coordinates match
        // what the user sees, and mirror to match the front-camera preview.
        if let connection = videoOutput.connection(with: .video) {
            if #available(iOS 17.0, *) {
                if connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }
            } else if connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
            if connection.isVideoMirroringSupported {
                connection.isVideoMirrored = true
            }
        }

        session.commitConfiguration()
    }

    func start() {
        queue.async { [weak self] in
            guard let self = self, !self.session.isRunning else { return }
            self.session.startRunning()
            DispatchQueue.main.async { self.isRunning = true }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.session.stopRunning()
            DispatchQueue.main.async { self.isRunning = false }
        }
    }

    func resetReps() {
        repCount = 0
        repStage = "up"
        DispatchQueue.main.async { self.poseResult.reps = 0 }
    }

    // MARK: - Pose processing

    private func processPose(_ observation: VNHumanBodyPoseObservation) {
        guard let points = try? observation.recognizedPoints(.all) else { return }

        var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        for (key, point) in points where point.confidence > 0.3 {
            joints[key] = CGPoint(x: point.location.x, y: 1 - point.location.y)
        }

        // FIX #4: framing gate — don't classify or coach a half-visible body.
        let core: [VNHumanBodyPoseObservation.JointName] = [.leftShoulder, .rightShoulder, .leftHip, .rightHip]
        let coreVisible = core.filter { joints[$0] != nil }.count
        let legsVisible = (joints[.leftKnee] != nil || joints[.rightKnee] != nil)

        if coreVisible < 3 {
            let msg = "Step back so your whole body is in view"
            speakIfNeeded(message: msg, isGood: false)
            publish(joints: joints, bodyVisible: false, feedback: msg, isGood: false)
            return
        }
        if !legsVisible {
            let msg = "Move back a little — I can't see your legs"
            speakIfNeeded(message: msg, isGood: false)
            publish(joints: joints, bodyVisible: false, feedback: msg, isGood: false)
            return
        }

        // FIX #1: classify with correctly-mapped features, then smooth over time
        let keypoints = buildKeypointArray(from: points)
        let (rawLabel, rawConf) = classifyExercise(keypoints: keypoints)
        let (exercise, confidence) = smoothedPrediction(rawLabel, rawConf)

        // FIX #3: EMA-smoothed angles kill frame-to-frame jitter
        ema(&smoothElbow,    calculateElbowAngle(joints: joints))
        ema(&smoothShoulder, calculateShoulderAngle(joints: joints))
        ema(&smoothHip,      calculateHipAngle(joints: joints))

        let elbowAngle = Int(smoothElbow)
        let shoulderAngle = Int(smoothShoulder)
        let hipAngle = Int(smoothHip)

        // Per-exercise rep counting
        let (newStage, counted) = CoachingEngine.shouldCountRep(
            exercise: exercise, elbow: elbowAngle, hip: hipAngle, stage: repStage)
        repStage = newStage
        if counted { repCount += 1 }

        let (isGoodForm, feedbackMessage) = CoachingEngine.feedback(
            exercise: exercise, elbow: elbowAngle, shoulder: shoulderAngle,
            hip: hipAngle, repStage: repStage)

        // Debounce on-screen feedback so instructions don't flicker every frame
        let now = Date()
        if feedbackMessage != lastFeedback && now.timeIntervalSince(lastFeedbackChange) > 1.2 {
            lastFeedback = feedbackMessage
            lastFeedbackIsGood = isGoodForm
            lastFeedbackChange = now
            speakIfNeeded(message: feedbackMessage, isGood: isGoodForm)
        }

        let displayName = classDisplayNames[exercise] ?? exercise.replacingOccurrences(of: "_", with: " ").capitalized

        DispatchQueue.main.async {
            self.poseResult = PoseResult(
                exercise: exercise, displayName: displayName,
                confidence: confidence, isGoodForm: self.lastFeedbackIsGood,
                feedback: self.lastFeedback, elbowAngle: elbowAngle,
                shoulderAngle: shoulderAngle, hipAngle: hipAngle,
                reps: self.repCount, joints: joints,
                imageSize: self.currentImageSize, bodyVisible: true
            )
        }
    }

    private func publish(joints: [VNHumanBodyPoseObservation.JointName: CGPoint],
                         bodyVisible: Bool, feedback: String, isGood: Bool) {
        DispatchQueue.main.async {
            var r = self.poseResult
            r.joints = joints
            r.bodyVisible = bodyVisible
            r.feedback = feedback
            r.isGoodForm = isGood
            r.imageSize = self.currentImageSize
            self.poseResult = r
        }
    }

    // MARK: - FIX #1: correct MediaPipe feature layout
    //
    // The classifier was trained on MediaPipe's 33-landmark order (132 features).
    // Vision joints must be written into their MATCHING MediaPipe slots —
    // not packed into slots 0-18 — or the model sees a scrambled body.
    private static let mediaPipeSlot: [(VNHumanBodyPoseObservation.JointName, Int)] = [
        (.nose, 0),
        (.leftEye, 2),  (.rightEye, 5),
        (.leftEar, 7),  (.rightEar, 8),
        (.leftShoulder, 11), (.rightShoulder, 12),
        (.leftElbow, 13),    (.rightElbow, 14),
        (.leftWrist, 15),    (.rightWrist, 16),
        (.leftHip, 23),      (.rightHip, 24),
        (.leftKnee, 25),     (.rightKnee, 26),
        (.leftAnkle, 27),    (.rightAnkle, 28),
    ]

    private func buildKeypointArray(from points: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint]) -> [Float] {
        var features = [Float](repeating: 0, count: 132)
        for (joint, slot) in Self.mediaPipeSlot {
            guard let p = points[joint], p.confidence > 0.1 else { continue }
            let base = slot * 4
            features[base]     = Float(p.location.x)
            features[base + 1] = Float(1 - p.location.y)   // MediaPipe y is top-down
            features[base + 2] = 0                          // z unavailable from Vision
            features[base + 3] = Float(p.confidence)
        }
        return features
    }

    private func classifyExercise(keypoints: [Float]) -> (String, Double) {
        guard let classifier = classifier else { return ("general_workout", 0.5) }
        do {
            let inputArray = try MLMultiArray(shape: [1, 132], dataType: .float32)
            for (i, val) in keypoints.enumerated() { inputArray[i] = NSNumber(value: val) }
            let output = try classifier.prediction(input: PoseClassifierInput(keypoints: inputArray))
            var scores: [Float] = []
            for i in 0..<output.logits.count { scores.append(output.logits[i].floatValue) }
            let softmax = softmaxScores(scores)
            let maxIndex = softmax.indices.max(by: { softmax[$0] < softmax[$1] }) ?? 0
            return (maxIndex < coreMLClasses.count ? coreMLClasses[maxIndex] : "general_workout", Double(softmax[maxIndex]))
        } catch {
            return ("general_workout", 0.5)
        }
    }

    // MARK: - FIX #3a: temporal smoothing of predictions
    //
    // Majority vote over the last 15 frames; only switch exercise when the
    // new label dominates AND is confident. Stops the label flickering.
    private func smoothedPrediction(_ raw: String, _ conf: Double) -> (String, Double) {
        predictionHistory.append((raw, conf))
        if predictionHistory.count > 15 { predictionHistory.removeFirst() }

        let counts = Dictionary(grouping: predictionHistory, by: { $0.label }).mapValues { $0.count }
        guard let (winner, count) = counts.max(by: { $0.value < $1.value }),
              count >= max(9, predictionHistory.count * 3 / 5) else {
            return (stableExercise, stableConfidence)
        }
        let avgConf = predictionHistory.filter { $0.label == winner }
                                       .map { $0.conf }.reduce(0, +) / Double(count)
        if winner != stableExercise {
            guard avgConf >= 0.6 else { return (stableExercise, stableConfidence) }
            repStage = "up"   // exercise changed: reset rep state
        }
        stableExercise = winner
        stableConfidence = avgConf
        return (winner, avgConf)
    }

    private func speakIfNeeded(message: String, isGood: Bool) {
        let now = Date()
        guard message != lastSpokenMessage && now.timeIntervalSince(lastSpeakTime) > minSpeakInterval else { return }
        lastSpokenMessage = message
        lastSpeakTime = now
        let utterance = AVSpeechUtterance(string: message)
        utterance.rate = 0.5
        utterance.pitchMultiplier = isGood ? 1.1 : 0.9
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.volume = 1.0
        synthesizer.stopSpeaking(at: .word)
        synthesizer.speak(utterance)
    }

    private func softmaxScores(_ logits: [Float]) -> [Float] {
        let maxLogit = logits.max() ?? 0
        let exps = logits.map { exp($0 - maxLogit) }
        let sum = exps.reduce(0, +)
        return exps.map { $0 / sum }
    }

    // MARK: - Angles

    private func ema(_ value: inout Double, _ newSample: Int) {
        value = 0.7 * value + 0.3 * Double(newSample)
    }

    private func angle(a: CGPoint, b: CGPoint, c: CGPoint) -> Int {
        let v1 = CGPoint(x: a.x-b.x, y: a.y-b.y)
        let v2 = CGPoint(x: c.x-b.x, y: c.y-b.y)
        let dot = v1.x*v2.x + v1.y*v2.y
        let mag = sqrt(v1.x*v1.x+v1.y*v1.y) * sqrt(v2.x*v2.x+v2.y*v2.y)
        guard mag > 0 else { return 90 }
        return Int(acos(max(-1, min(1, dot/mag))) * 180 / .pi)
    }

    private func calculateElbowAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let s = joints[.rightShoulder], let e = joints[.rightElbow], let w = joints[.rightWrist] { return angle(a:s,b:e,c:w) }
        if let s = joints[.leftShoulder],  let e = joints[.leftElbow],  let w = joints[.leftWrist]  { return angle(a:s,b:e,c:w) }
        return 160
    }

    private func calculateShoulderAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let h = joints[.rightHip], let s = joints[.rightShoulder], let e = joints[.rightElbow] { return angle(a:h,b:s,c:e) }
        if let h = joints[.leftHip],  let s = joints[.leftShoulder],  let e = joints[.leftElbow]  { return angle(a:h,b:s,c:e) }
        return 10
    }

    private func calculateHipAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let s = joints[.rightShoulder], let h = joints[.rightHip], let k = joints[.rightKnee] { return angle(a:s,b:h,c:k) }
        if let s = joints[.leftShoulder],  let h = joints[.leftHip],  let k = joints[.leftKnee]  { return angle(a:s,b:h,c:k) }
        return 175
    }
}

// MARK: - AVCapture Delegate
extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        currentImageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer),
                                  height: CVPixelBufferGetHeight(pixelBuffer))
        let request = VNDetectHumanBodyPoseRequest { [weak self] req, _ in
            guard let obs = (req.results as? [VNHumanBodyPoseObservation])?.first else { return }
            self?.processPose(obs)
        }
        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up).perform([request])
    }
}

// MARK: - Camera Preview (UIViewRepresentable)
struct CameraPreview: UIViewRepresentable {
    let manager: CameraManager

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.videoPreviewLayer.session = manager.session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.videoPreviewLayer.session = manager.session
    }
}

class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

// MARK: - Skeleton Overlay
//
// FIX #2b: maps normalized Vision coordinates through the same aspect-fill
// transform the preview layer uses, so the skeleton sits ON the body.
// Keeps the green/red form coloring. `imageSize` is optional — defaults to
// the portrait 720x1280 buffer, so existing call sites compile unchanged.
struct RealSkeletonOverlay: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    let frameSize: CGSize
    let isGoodForm: Bool
    var imageSize: CGSize = CGSize(width: 720, height: 1280)

    private let connections: [(VNHumanBodyPoseObservation.JointName, VNHumanBodyPoseObservation.JointName)] = [
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.neck, .leftShoulder), (.neck, .rightShoulder),
    ]

    var boneColor: Color { isGoodForm ? Color(hex: "22c55e") : Color(hex: "ef4444") }

    // Aspect-fill mapping: normalized image point -> view point
    private func mapped(_ p: CGPoint, in size: CGSize) -> CGPoint {
        let imgAspect = imageSize.width / imageSize.height
        let viewAspect = size.width / size.height
        if imgAspect > viewAspect {
            // image wider than view: height fits, sides cropped
            let scaledW = size.height * imgAspect
            let xOff = (size.width - scaledW) / 2
            return CGPoint(x: p.x * scaledW + xOff, y: p.y * size.height)
        } else {
            // image taller than view: width fits, top/bottom cropped
            let scaledH = size.width / imgAspect
            let yOff = (size.height - scaledH) / 2
            return CGPoint(x: p.x * size.width, y: p.y * scaledH + yOff)
        }
    }

    var body: some View {
        Canvas { ctx, size in
            for (a, b) in connections {
                guard let ja = joints[a], let jb = joints[b] else { continue }
                let pa = mapped(ja, in: size)
                let pb = mapped(jb, in: size)
                var path = Path(); path.move(to: pa); path.addLine(to: pb)
                ctx.stroke(path, with: .color(boneColor.opacity(0.25)),
                           style: StrokeStyle(lineWidth: 10, lineCap: .round))
                ctx.stroke(path, with: .color(boneColor.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            for (_, p) in joints {
                let pt = mapped(p, in: size)
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-7,y:pt.y-7,width:14,height:14)),
                         with: .color(boneColor.opacity(0.25)))
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)),
                         with: .color(boneColor))
            }
        }
    }
}
