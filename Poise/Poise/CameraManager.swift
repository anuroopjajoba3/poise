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
            if elbow < 90 && stage == "up"   { return ("down", true) }
        case "bicep_curl":
            if elbow > 155 && stage == "up"  { return ("down", false) }
            if elbow < 60 && stage == "down" { return ("up", true) }
        case "deadlift":
            if hip > 150 && stage == "down"  { return ("up", false) }
            if hip < 120 && stage == "up"    { return ("down", true) }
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
}

// MARK: - Camera Manager
class CameraManager: NSObject, ObservableObject {
    @Published var poseResult = PoseResult()
    @Published var isRunning = false

    let session = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "com.poise.camera", qos: .userInteractive)
    private var classifier: PoseClassifier?

    private var repStage = "up"
    private var repCount = 0

    private let synthesizer = AVSpeechSynthesizer()
    private var lastSpokenMessage = ""
    private var lastSpeakTime: Date = Date(timeIntervalSince1970: 0)
    private let minSpeakInterval: TimeInterval = 3.5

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

    private func processPose(_ observation: VNHumanBodyPoseObservation) {
        guard let points = try? observation.recognizedPoints(.all) else { return }

        // Build display joints with y-flip for screen rendering
        var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        for (key, point) in points where point.confidence > 0.3 {
            joints[key] = CGPoint(x: point.location.x, y: 1 - point.location.y)
        }

        let keypoints = buildMediaPipeStyleKeypoints(from: points)
        let (exercise, confidence) = classifyExercise(keypoints: keypoints)
        let elbowAngle    = calculateElbowAngle(joints: joints)
        let shoulderAngle = calculateShoulderAngle(joints: joints)
        let hipAngle      = calculateHipAngle(joints: joints)

        let (isGoodForm, feedbackMessage) = CoachingEngine.feedback(
            exercise: exercise, elbow: elbowAngle, shoulder: shoulderAngle,
            hip: hipAngle, repStage: repStage
        )
        let (newStage, counted) = CoachingEngine.shouldCountRep(
            exercise: exercise, elbow: elbowAngle, hip: hipAngle, stage: repStage
        )
        repStage = newStage
        if counted { repCount += 1 }

        speakIfNeeded(message: feedbackMessage, isGood: isGoodForm)

        let displayName = classDisplayNames[exercise] ?? exercise.replacingOccurrences(of: "_", with: " ").capitalized

        DispatchQueue.main.async {
            self.poseResult = PoseResult(
                exercise: exercise, displayName: displayName, confidence: confidence,
                isGoodForm: isGoodForm, feedback: feedbackMessage,
                elbowAngle: elbowAngle, shoulderAngle: shoulderAngle, hipAngle: hipAngle,
                reps: self.repCount, joints: joints
            )
        }
    }

    // KEY FIX: Map Apple Vision 19 joints → MediaPipe 33 joint format [x, y, z, visibility]
    // MediaPipe joint order (indices 0-32):
    // 0:nose, 1:left_eye_inner, 2:left_eye, 3:left_eye_outer, 4:right_eye_inner,
    // 5:right_eye, 6:right_eye_outer, 7:left_ear, 8:right_ear, 9:mouth_left,
    // 10:mouth_right, 11:left_shoulder, 12:right_shoulder, 13:left_elbow,
    // 14:right_elbow, 15:left_wrist, 16:right_wrist, 17:left_pinky, 18:right_pinky,
    // 19:left_index, 20:right_index, 21:left_thumb, 22:right_thumb,
    // 23:left_hip, 24:right_hip, 25:left_knee, 26:right_knee,
    // 27:left_ankle, 28:right_ankle, 29:left_heel, 30:right_heel,
    // 31:left_foot_index, 32:right_foot_index
    private func buildMediaPipeStyleKeypoints(from points: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint]) -> [Float] {

        func get(_ joint: VNHumanBodyPoseObservation.JointName) -> (x: Float, y: Float, conf: Float) {
            if let p = points[joint], p.confidence > 0.1 {
                return (Float(p.location.x), Float(p.location.y), Float(p.confidence))
            }
            return (0.0, 0.0, 0.0)
        }

        // Apple Vision joints we have:
        let nose      = get(.nose)
        let lEye      = get(.leftEye)
        let rEye      = get(.rightEye)
        let lEar      = get(.leftEar)
        let rEar      = get(.rightEar)
        let neck      = get(.neck)
        let lShoulder = get(.leftShoulder)
        let rShoulder = get(.rightShoulder)
        let lElbow    = get(.leftElbow)
        let rElbow    = get(.rightElbow)
        let lWrist    = get(.leftWrist)
        let rWrist    = get(.rightWrist)
        let lHip      = get(.leftHip)
        let rHip      = get(.rightHip)
        let lKnee     = get(.leftKnee)
        let rKnee     = get(.rightKnee)
        let lAnkle    = get(.leftAnkle)
        let rAnkle    = get(.rightAnkle)
        let root      = get(.root)

        // Build 33 × 4 = 132 floats in MediaPipe order
        // For missing joints interpolate from available ones
        func entry(_ j: (x: Float, y: Float, conf: Float)) -> [Float] {
            [j.x, j.y, 0.0, j.conf]
        }

        var kp: [Float] = []
        kp += entry(nose)                                                    // 0 nose
        kp += entry(lEye)                                                    // 1 left_eye_inner
        kp += entry(lEye)                                                    // 2 left_eye
        kp += entry(lEye)                                                    // 3 left_eye_outer
        kp += entry(rEye)                                                    // 4 right_eye_inner
        kp += entry(rEye)                                                    // 5 right_eye
        kp += entry(rEye)                                                    // 6 right_eye_outer
        kp += entry(lEar)                                                    // 7 left_ear
        kp += entry(rEar)                                                    // 8 right_ear
        kp += entry(nose)                                                    // 9 mouth_left (approx)
        kp += entry(nose)                                                    // 10 mouth_right (approx)
        kp += entry(lShoulder)                                               // 11 left_shoulder ✓
        kp += entry(rShoulder)                                               // 12 right_shoulder ✓
        kp += entry(lElbow)                                                  // 13 left_elbow ✓
        kp += entry(rElbow)                                                  // 14 right_elbow ✓
        kp += entry(lWrist)                                                  // 15 left_wrist ✓
        kp += entry(rWrist)                                                  // 16 right_wrist ✓
        kp += entry(lWrist)                                                  // 17 left_pinky (approx)
        kp += entry(rWrist)                                                  // 18 right_pinky (approx)
        kp += entry(lWrist)                                                  // 19 left_index (approx)
        kp += entry(rWrist)                                                  // 20 right_index (approx)
        kp += entry(lWrist)                                                  // 21 left_thumb (approx)
        kp += entry(rWrist)                                                  // 22 right_thumb (approx)
        kp += entry(lHip)                                                    // 23 left_hip ✓
        kp += entry(rHip)                                                    // 24 right_hip ✓
        kp += entry(lKnee)                                                   // 25 left_knee ✓
        kp += entry(rKnee)                                                   // 26 right_knee ✓
        kp += entry(lAnkle)                                                  // 27 left_ankle ✓
        kp += entry(rAnkle)                                                  // 28 right_ankle ✓
        kp += entry(lAnkle)                                                  // 29 left_heel (approx)
        kp += entry(rAnkle)                                                  // 30 right_heel (approx)
        kp += entry(lAnkle)                                                  // 31 left_foot_index (approx)
        kp += entry(rAnkle)                                                  // 32 right_foot_index (approx)

        return Array(kp.prefix(132))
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
            let confidence = Double(softmax[maxIndex])
            let exercise = maxIndex < coreMLClasses.count ? coreMLClasses[maxIndex] : "general_workout"
            print("🏋️ \(exercise) @ \(Int(confidence * 100))% | scores: \(softmax.map { String(format: "%.2f", $0) })")
            return (exercise, confidence)
        } catch {
            print("❌ Classification error: \(error)")
            return ("general_workout", 0.5)
        }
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
        if let s = joints[.leftShoulder], let e = joints[.leftElbow], let w = joints[.leftWrist] { return angle(a:s,b:e,c:w) }
        return 90
    }

    private func calculateShoulderAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let h = joints[.rightHip], let s = joints[.rightShoulder], let e = joints[.rightElbow] { return angle(a:h,b:s,c:e) }
        if let h = joints[.leftHip], let s = joints[.leftShoulder], let e = joints[.leftElbow] { return angle(a:h,b:s,c:e) }
        return 0
    }

    private func calculateHipAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let s = joints[.rightShoulder], let h = joints[.rightHip], let k = joints[.rightKnee] { return angle(a:s,b:h,c:k) }
        if let s = joints[.leftShoulder], let h = joints[.leftHip], let k = joints[.leftKnee] { return angle(a:s,b:h,c:k) }
        return 180
    }
}

// MARK: - AVCapture Delegate
extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectHumanBodyPoseRequest { [weak self] req, _ in
            guard let obs = (req.results as? [VNHumanBodyPoseObservation])?.first else { return }
            self?.processPose(obs)
        }
        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up).perform([request])
    }
}

// MARK: - Camera Preview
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
struct RealSkeletonOverlay: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    let frameSize: CGSize
    let isGoodForm: Bool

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

    private func pt(_ j: VNHumanBodyPoseObservation.JointName) -> CGPoint? {
        guard let p = joints[j] else { return nil }
        return CGPoint(x: p.x * frameSize.width, y: p.y * frameSize.height)
    }

    var boneColor: Color { isGoodForm ? Color(hex: "22c55e") : Color(hex: "ef4444") }

    var body: some View {
        Canvas { ctx, size in
            for (a, b) in connections {
                guard let pa = pt(a), let pb = pt(b) else { continue }
                var path = Path(); path.move(to: pa); path.addLine(to: pb)
                ctx.stroke(path, with: .color(boneColor.opacity(0.25)),
                           style: StrokeStyle(lineWidth: 10, lineCap: .round))
                ctx.stroke(path, with: .color(boneColor.opacity(0.9)),
                           style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            for (_, p) in joints {
                let pt = CGPoint(x: p.x * size.width, y: p.y * size.height)
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-7,y:pt.y-7,width:14,height:14)),
                         with: .color(boneColor.opacity(0.25)))
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)),
                         with: .color(boneColor))
            }
        }
    }
}
