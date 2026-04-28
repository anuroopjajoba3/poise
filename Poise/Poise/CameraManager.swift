import Combine
import AVFoundation
import Vision
import CoreML
import SwiftUI

// MARK: - Exercise Classes
let coreMLClasses = ["bicep_curl", "deadlift", "general_workout", "pushup", "yoga"]
let classDisplayNames: [String: String] = [
    "bicep_curl":      "Bicep Curl",
    "deadlift":        "Deadlift",
    "general_workout": "Workout",
    "pushup":          "Push Up",
    "yoga":            "Yoga",
]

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
    private var repStage = "down"
    private var repCount = 0

    override init() {
        super.init()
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

        // Use back camera — more reliable for full body
        let position: AVCaptureDevice.Position = .front
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            print("❌ Camera input failed")
            session.commitConfiguration()
            return
        }
        session.addInput(input)

        videoOutput.setSampleBufferDelegate(self, queue: queue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]

        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
        }

        if let connection = videoOutput.connection(with: .video) {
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
        repStage = "down"
        DispatchQueue.main.async { self.poseResult.reps = 0 }
    }

    private func processPose(_ observation: VNHumanBodyPoseObservation) {
        guard let points = try? observation.recognizedPoints(.all) else { return }

        var joints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        for (key, point) in points where point.confidence > 0.3 {
            joints[key] = CGPoint(x: point.location.x, y: 1 - point.location.y)
        }

        let keypoints = buildKeypointArray(from: points)
        let (exercise, confidence) = classifyExercise(keypoints: keypoints)
        let elbowAngle    = calculateElbowAngle(joints: joints)
        let shoulderAngle = calculateShoulderAngle(joints: joints)
        let hipAngle      = calculateHipAngle(joints: joints)

        countReps(elbowAngle: elbowAngle)

        let (isGoodForm, feedback) = analyzeForm(
            exercise: exercise,
            elbowAngle: elbowAngle,
            shoulderAngle: shoulderAngle,
            hipAngle: hipAngle
        )

        let displayName = classDisplayNames[exercise] ?? exercise.replacingOccurrences(of: "_", with: " ").capitalized

        DispatchQueue.main.async {
            self.poseResult = PoseResult(
                exercise: exercise, displayName: displayName,
                confidence: confidence, isGoodForm: isGoodForm,
                feedback: feedback, elbowAngle: elbowAngle,
                shoulderAngle: shoulderAngle, hipAngle: hipAngle,
                reps: self.repCount, joints: joints
            )
        }
    }

    private func buildKeypointArray(from points: [VNHumanBodyPoseObservation.JointName: VNRecognizedPoint]) -> [Float] {
        let jointNames: [VNHumanBodyPoseObservation.JointName] = [
            .nose, .leftEye, .rightEye, .leftEar, .rightEar,
            .leftShoulder, .rightShoulder,
            .leftElbow, .rightElbow,
            .leftWrist, .rightWrist,
            .leftHip, .rightHip,
            .leftKnee, .rightKnee,
            .leftAnkle, .rightAnkle,
            .neck, .root
        ]
        var features: [Float] = []
        for i in 0..<33 {
            if i < jointNames.count, let point = points[jointNames[i]] {
                features.append(Float(point.location.x))
                features.append(Float(1 - point.location.y))
                features.append(0.0)
                features.append(Float(point.confidence))
            } else {
                features.append(contentsOf: [0, 0, 0, 0])
            }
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
        if let s = joints[.leftShoulder],  let e = joints[.leftElbow],  let w = joints[.leftWrist]  { return angle(a:s,b:e,c:w) }
        return 90
    }

    private func calculateShoulderAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let h = joints[.rightHip], let s = joints[.rightShoulder], let e = joints[.rightElbow] { return angle(a:h,b:s,c:e) }
        if let h = joints[.leftHip],  let s = joints[.leftShoulder],  let e = joints[.leftElbow]  { return angle(a:h,b:s,c:e) }
        return 0
    }

    private func calculateHipAngle(joints: [VNHumanBodyPoseObservation.JointName: CGPoint]) -> Int {
        if let s = joints[.rightShoulder], let h = joints[.rightHip], let k = joints[.rightKnee] { return angle(a:s,b:h,c:k) }
        if let s = joints[.leftShoulder],  let h = joints[.leftHip],  let k = joints[.leftKnee]  { return angle(a:s,b:h,c:k) }
        return 180
    }

    private func countReps(elbowAngle: Int) {
        if elbowAngle > 160 { repStage = "down" }
        else if elbowAngle < 70 && repStage == "down" { repStage = "up"; repCount += 1 }
    }

    private func analyzeForm(exercise: String, elbowAngle: Int, shoulderAngle: Int, hipAngle: Int) -> (Bool, String) {
        switch exercise {
        case "pushup":
            if hipAngle < 155 { return (false, "Keep your body straight — hips too high") }
            if elbowAngle > 155 { return (false, "Lower your chest closer to the ground") }
            return (true, "Great push up form! Keep it up.")
        case "bicep_curl":
            if shoulderAngle > 35 { return (false, "Keep your elbows close to your sides") }
            return (true, "Perfect curl! Squeeze at the top.")
        case "deadlift":
            if hipAngle < 120 { return (false, "Keep your back straighter") }
            return (true, "Good deadlift form!")
        case "yoga":
            return (true, "Beautiful pose! Breathe and hold steady.")
        default:
            return (true, "Looking good — keep it up!")
        }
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

// PreviewView — uses AVCaptureVideoPreviewLayer as its backing layer
class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}

// MARK: - Skeleton Overlay
struct RealSkeletonOverlay: View {
    let joints: [VNHumanBodyPoseObservation.JointName: CGPoint]
    let frameSize: CGSize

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

    var body: some View {
        Canvas { ctx, size in
            for (a, b) in connections {
                guard let pa = pt(a), let pb = pt(b) else { continue }
                var path = Path(); path.move(to: pa); path.addLine(to: pb)
                ctx.stroke(path, with: .color(Color(hex:"7c3aed").opacity(0.2)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                ctx.stroke(path, with: .color(Color(hex:"c4b5fd").opacity(0.9)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            }
            for (_, p) in joints {
                let pt = CGPoint(x: p.x * size.width, y: p.y * size.height)
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-7,y:pt.y-7,width:14,height:14)), with: .color(Color(hex:"a78bfa").opacity(0.25)))
                ctx.fill(Path(ellipseIn: CGRect(x:pt.x-4,y:pt.y-4,width:8,height:8)), with: .color(Color(hex:"c4b5fd")))
            }
        }
    }
}
