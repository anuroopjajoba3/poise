import SwiftUI
import Combine
import AVFoundation

// MARK: - Exercise Angle Targets
struct ExerciseAngles {
    let name: String
    let elbowRange: ClosedRange<Int>?
    let shoulderRange: ClosedRange<Int>?
    let hipRange: ClosedRange<Int>?
    let keyPoints: [String]         // what to focus on
    let coachingCues: [String]      // good form cues
    let corrections: [(condition: String, cue: String)] // what to say when wrong
}

let exerciseGuides: [String: ExerciseAngles] = [
    "Push Up": ExerciseAngles(
        name: "Push Up",
        elbowRange: 80...110,
        shoulderRange: 40...60,
        hipRange: 165...180,
        keyPoints: ["Keep body in a straight line", "Elbows at 45 degrees", "Core tight throughout"],
        coachingCues: ["Perfect form, keep going!", "Great push up!", "Strong rep, well done!"],
        corrections: [
            ("hip_low",  "Raise your hips, keep body straight"),
            ("hip_high", "Lower your hips, body should be flat"),
            ("elbow_wide", "Bring elbows closer to your body"),
            ("not_low_enough", "Lower your chest more, full range of motion"),
        ]
    ),
    "Bicep Curl": ExerciseAngles(
        name: "Bicep Curl",
        elbowRange: 30...150,
        shoulderRange: 0...20,
        hipRange: nil,
        keyPoints: ["Keep elbows pinned to your sides", "Squeeze at the top", "Control the lowering"],
        coachingCues: ["Perfect curl!", "Great squeeze at the top!", "Strong rep!"],
        corrections: [
            ("shoulder_swinging", "Stop swinging — pin your elbows to your sides"),
            ("too_fast", "Slow down, control the movement"),
            ("not_full_range", "Curl all the way up for full range"),
        ]
    ),
    "Squat": ExerciseAngles(
        name: "Squat",
        elbowRange: nil,
        shoulderRange: nil,
        hipRange: 80...100,
        keyPoints: ["Feet shoulder-width apart", "Knees over toes", "Chest up throughout"],
        coachingCues: ["Deep squat, great form!", "Knees tracking perfectly!", "Strong squat!"],
        corrections: [
            ("not_deep_enough", "Go deeper, thighs parallel to floor"),
            ("chest_falling", "Keep your chest up, don't lean forward"),
            ("knees_in", "Push your knees out over your toes"),
        ]
    ),
    "Plank": ExerciseAngles(
        name: "Plank",
        elbowRange: nil,
        shoulderRange: nil,
        hipRange: 165...180,
        keyPoints: ["Body in a straight line", "Core braced tight", "Don't let hips drop"],
        coachingCues: ["Solid plank, hold it!", "Core is tight, great!", "Almost there, keep holding!"],
        corrections: [
            ("hips_dropping", "Raise your hips, squeeze your core"),
            ("hips_high", "Lower your hips, body should be flat"),
            ("shoulders_sagging", "Push the floor away, brace your shoulders"),
        ]
    ),
    "Shoulder Press": ExerciseAngles(
        name: "Shoulder Press",
        elbowRange: 80...170,
        shoulderRange: 80...180,
        hipRange: nil,
        keyPoints: ["Start at shoulder height", "Press straight overhead", "Full extension at top"],
        coachingCues: ["Great press!", "Full extension, nice!", "Strong overhead!"],
        corrections: [
            ("not_full_extension", "Press all the way up, full extension"),
            ("arching_back", "Don't arch your back, brace your core"),
        ]
    ),
    "Lateral Raise": ExerciseAngles(
        name: "Lateral Raise",
        elbowRange: nil,
        shoulderRange: 80...100,
        hipRange: nil,
        keyPoints: ["Slight bend in elbows", "Raise to shoulder height", "Control the lowering"],
        coachingCues: ["Perfect raise!", "Great shoulder activation!", "Nice and controlled!"],
        corrections: [
            ("too_high", "Stop at shoulder height, don't go higher"),
            ("using_momentum", "Slow down, control the movement"),
        ]
    ),
    "Glute Bridge": ExerciseAngles(
        name: "Glute Bridge",
        elbowRange: nil,
        shoulderRange: nil,
        hipRange: 150...180,
        keyPoints: ["Press through your heels", "Squeeze glutes at top", "Keep knees stable"],
        coachingCues: ["Great bridge!", "Glutes firing perfectly!", "Strong hip extension!"],
        corrections: [
            ("not_high_enough", "Drive hips higher, squeeze your glutes"),
            ("knees_collapsing", "Keep your knees stable, don't let them fall in"),
        ]
    ),
]

// MARK: - Animated Demo Skeleton
struct DemoSkeletonView: View {
    let exerciseName: String
    @State private var phase: Double = 0
    @State private var animating = false
    let timer = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let joints = jointsFor(exercise: exerciseName, phase: phase, in: CGSize(width: w, height: h))
            let connections: [(String, String)] = [
                ("head", "neck"), ("neck", "lshoulder"), ("neck", "rshoulder"),
                ("lshoulder", "lelbow"), ("lelbow", "lwrist"),
                ("rshoulder", "relbow"), ("relbow", "rwrist"),
                ("lshoulder", "lhip"), ("rshoulder", "rhip"),
                ("lhip", "rhip"), ("lhip", "lknee"), ("rknip", "rknee"),
                ("lknee", "lankle"), ("rknee", "rankle"),
                ("lhip", "lknee"), ("rhip", "rknee")
            ]

            Canvas { ctx, size in
                // Draw bones
                for (a, b) in connections {
                    guard let pa = joints[a], let pb = joints[b] else { continue }
                    var path = Path()
                    path.move(to: pa)
                    path.addLine(to: pb)
                    ctx.stroke(path, with: .color(Color(hex: "7c3aed").opacity(0.3)),
                               style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    ctx.stroke(path, with: .color(Color(hex: "c4b5fd")),
                               style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
                // Draw joints
                for (_, pt) in joints {
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x-8, y: pt.y-8, width: 16, height: 16)),
                             with: .color(Color(hex: "7c3aed").opacity(0.2)))
                    ctx.fill(Path(ellipseIn: CGRect(x: pt.x-4, y: pt.y-4, width: 8, height: 8)),
                             with: .color(Color(hex: "c4b5fd")))
                }
            }
        }
        .onReceive(timer) { _ in
            guard animating else { return }
            phase += 0.02
            if phase > 1 { phase = 0 }
        }
        .onAppear { animating = true }
        .onDisappear { animating = false }
    }

    func jointsFor(exercise: String, phase: Double, in size: CGSize) -> [String: CGPoint] {
        let cx = size.width / 2
        let cy = size.height * 0.45
        let ease = sin(phase * .pi)

        switch exercise {
        case "Push Up":
            let elbowBend = CGFloat(ease * 60)
            return [
                "head":     CGPoint(x: cx, y: cy - 120),
                "neck":     CGPoint(x: cx, y: cy - 95),
                "lshoulder":CGPoint(x: cx - 45, y: cy - 80),
                "rshoulder":CGPoint(x: cx + 45, y: cy - 80),
                "lelbow":   CGPoint(x: cx - 45, y: cy - 80 + elbowBend),
                "relbow":   CGPoint(x: cx + 45, y: cy - 80 + elbowBend),
                "lwrist":   CGPoint(x: cx - 45, y: cy - 80 + elbowBend + 40),
                "rwrist":   CGPoint(x: cx + 45, y: cy - 80 + elbowBend + 40),
                "lhip":     CGPoint(x: cx - 20, y: cy - 10),
                "rhip":     CGPoint(x: cx + 20, y: cy - 10),
                "lknee":    CGPoint(x: cx - 22, y: cy + 60),
                "rknee":    CGPoint(x: cx + 22, y: cy + 60),
                "rknip":    CGPoint(x: cx + 20, y: cy - 10),
                "lankle":   CGPoint(x: cx - 24, y: cy + 120),
                "rankle":   CGPoint(x: cx + 24, y: cy + 120),
            ]

        case "Bicep Curl":
            let curlAngle = CGFloat(ease * 100)
            return [
                "head":     CGPoint(x: cx, y: cy - 130),
                "neck":     CGPoint(x: cx, y: cy - 105),
                "lshoulder":CGPoint(x: cx - 40, y: cy - 85),
                "rshoulder":CGPoint(x: cx + 40, y: cy - 85),
                "lelbow":   CGPoint(x: cx - 45, y: cy - 35),
                "relbow":   CGPoint(x: cx + 45, y: cy - 35),
                "lwrist":   CGPoint(x: cx - 50, y: cy - 35 - curlAngle * 0.6),
                "rwrist":   CGPoint(x: cx + 50, y: cy - 35 - curlAngle * 0.6),
                "lhip":     CGPoint(x: cx - 20, y: cy + 20),
                "rhip":     CGPoint(x: cx + 20, y: cy + 20),
                "lknee":    CGPoint(x: cx - 22, y: cy + 90),
                "rknee":    CGPoint(x: cx + 22, y: cy + 90),
                "rknip":    CGPoint(x: cx + 20, y: cy + 20),
                "lankle":   CGPoint(x: cx - 24, y: cy + 155),
                "rankle":   CGPoint(x: cx + 24, y: cy + 155),
            ]

        case "Squat":
            let squat = CGFloat(ease * 70)
            return [
                "head":     CGPoint(x: cx, y: cy - 130 + squat * 0.5),
                "neck":     CGPoint(x: cx, y: cy - 105 + squat * 0.5),
                "lshoulder":CGPoint(x: cx - 40, y: cy - 85 + squat * 0.5),
                "rshoulder":CGPoint(x: cx + 40, y: cy - 85 + squat * 0.5),
                "lelbow":   CGPoint(x: cx - 55, y: cy - 50 + squat * 0.5),
                "relbow":   CGPoint(x: cx + 55, y: cy - 50 + squat * 0.5),
                "lwrist":   CGPoint(x: cx - 60, y: cy - 15 + squat * 0.5),
                "rwrist":   CGPoint(x: cx + 60, y: cy - 15 + squat * 0.5),
                "lhip":     CGPoint(x: cx - 25, y: cy + 10 + squat * 0.5),
                "rhip":     CGPoint(x: cx + 25, y: cy + 10 + squat * 0.5),
                "lknee":    CGPoint(x: cx - 35, y: cy + 70 + squat * 0.3),
                "rknee":    CGPoint(x: cx + 35, y: cy + 70 + squat * 0.3),
                "rknip":    CGPoint(x: cx + 25, y: cy + 10 + squat * 0.5),
                "lankle":   CGPoint(x: cx - 30, y: cy + 150),
                "rankle":   CGPoint(x: cx + 30, y: cy + 150),
            ]

        default:
            // Generic standing figure with arm movement
            let armMove = CGFloat(ease * 40)
            return [
                "head":     CGPoint(x: cx, y: cy - 130),
                "neck":     CGPoint(x: cx, y: cy - 105),
                "lshoulder":CGPoint(x: cx - 40, y: cy - 85),
                "rshoulder":CGPoint(x: cx + 40, y: cy - 85),
                "lelbow":   CGPoint(x: cx - 55, y: cy - 50 + armMove),
                "relbow":   CGPoint(x: cx + 55, y: cy - 50 + armMove),
                "lwrist":   CGPoint(x: cx - 60, y: cy - 15 + armMove),
                "rwrist":   CGPoint(x: cx + 60, y: cy - 15 + armMove),
                "lhip":     CGPoint(x: cx - 20, y: cy + 20),
                "rhip":     CGPoint(x: cx + 20, y: cy + 20),
                "lknee":    CGPoint(x: cx - 22, y: cy + 90),
                "rknee":    CGPoint(x: cx + 22, y: cy + 90),
                "rknip":    CGPoint(x: cx + 20, y: cy + 20),
                "lankle":   CGPoint(x: cx - 24, y: cy + 155),
                "rankle":   CGPoint(x: cx + 24, y: cy + 155),
            ]
        }
    }
}

// MARK: - Exercise Demo View
struct ExerciseDemoView: View {
    let exercise: Exercise
    @Environment(\.dismiss) var dismiss
    @State private var showWorkout = false
    @State private var currentStep = 0
    @State private var isNarrating = false
    private let synthesizer = AVSpeechSynthesizer()

    var guide: ExerciseAngles? { exerciseGuides[exercise.name] }

    var body: some View {
        ZStack {
            Color(hex: "0c0c0e").ignoresSafeArea()
            RadialGradient(colors: [Color(hex: "2d0060").opacity(0.5), .clear],
                           center: .init(x: 0.5, y: 0.4),
                           startRadius: 0, endRadius: 350)
                .ignoresSafeArea()

            VStack(spacing: 0) {

                // Top bar
                HStack {
                    Button(action: { dismiss() }) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color.white.opacity(0.1))
                                .frame(width: 36, height: 36)
                            Image(systemName: "xmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }
                    Spacer()
                    Text("How to: \(exercise.name)")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { narrateInstructions() }) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isNarrating ? Color(hex: "7c3aed") : Color.white.opacity(0.1))
                                .frame(width: 36, height: 36)
                            Image(systemName: isNarrating ? "speaker.wave.3.fill" : "speaker.fill")
                                .font(.system(size: 14))
                                .foregroundColor(.white)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 56)
                .padding(.bottom, 16)

                // Animated skeleton demo
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(hex: "080810"))
                        .frame(height: 280)

                    DemoSkeletonView(exerciseName: exercise.name)
                        .frame(height: 280)

                    // Exercise name overlay
                    VStack {
                        Spacer()
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("DEMO MODE")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(Color(hex: "7c3aed"))
                                    .tracking(2)
                                Text(exercise.name)
                                    .font(.system(size: 16, weight: .black))
                                    .foregroundColor(.white)
                            }
                            Spacer()
                            // Animated indicator
                            HStack(spacing: 3) {
                                ForEach(0..<3) { i in
                                    Circle()
                                        .fill(Color(hex: "7c3aed"))
                                        .frame(width: 5, height: 5)
                                        .opacity(0.6)
                                }
                            }
                        }
                        .padding(16)
                    }
                }
                .padding(.horizontal, 20)

                // Key points
                VStack(alignment: .leading, spacing: 12) {
                    Text("KEY POINTS")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: "7c3aed"))
                        .tracking(2)
                        .padding(.top, 20)

                    if let guide = guide {
                        ForEach(guide.keyPoints.indices, id: \.self) { i in
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(i == currentStep ? Color(hex: "7c3aed") : Color.white.opacity(0.1))
                                        .frame(width: 28, height: 28)
                                    Text("\(i + 1)")
                                        .font(.system(size: 11, weight: .black))
                                        .foregroundColor(.white)
                                }
                                Text(guide.keyPoints[i])
                                    .font(.system(size: 14, weight: i == currentStep ? .bold : .regular))
                                    .foregroundColor(i == currentStep ? .white : .white.opacity(0.5))
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(i == currentStep ? Color(hex: "7c3aed").opacity(0.15) : Color.clear)
                            )
                            .onTapGesture { currentStep = i }
                        }
                    }
                }
                .padding(.horizontal, 20)

                Spacer()

                // Target angles
                if let guide = guide {
                    HStack(spacing: 8) {
                        if let elbow = guide.elbowRange {
                            AngleBadge(label: "Elbow", range: "\(elbow.lowerBound)–\(elbow.upperBound)°")
                        }
                        if let shoulder = guide.shoulderRange {
                            AngleBadge(label: "Shoulder", range: "\(shoulder.lowerBound)–\(shoulder.upperBound)°")
                        }
                        if let hip = guide.hipRange {
                            AngleBadge(label: "Hip", range: "\(hip.lowerBound)–\(hip.upperBound)°")
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 16)
                }

                // Start button
                Button(action: { showWorkout = true }) {
                    HStack {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 16))
                        Text("Start — Poise Will Coach You")
                            .font(.system(size: 16, weight: .black))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Color(hex: "7c3aed"))
                    .foregroundColor(.white)
                    .cornerRadius(16)
                    .shadow(color: Color(hex: "7c3aed").opacity(0.4), radius: 12, x: 0, y: 6)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 40)
            }
        }
        .fullScreenCover(isPresented: $showWorkout) {
            WorkoutView(exercise: exercise)
        }
    }

    func narrateInstructions() {
        guard let guide = guide else { return }
        synthesizer.stopSpeaking(at: .immediate)
        isNarrating = true

        let text = "\(exercise.name). " + guide.keyPoints.joined(separator: ". ") + ". When you're ready, tap Start and Poise will coach your form in real time."
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = 0.48
        utterance.pitchMultiplier = 1.0
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")

        synthesizer.speak(utterance)

        DispatchQueue.main.asyncAfter(deadline: .now() + Double(text.count) / 15) {
            isNarrating = false
        }
    }
}

// MARK: - Angle Badge
struct AngleBadge: View {
    let label: String
    let range: String

    var body: some View {
        VStack(spacing: 3) {
            Text(range)
                .font(.system(size: 13, weight: .black, design: .monospaced))
                .foregroundColor(Color(hex: "c4b5fd"))
            Text(label.uppercased())
                .font(.system(size: 8, weight: .bold))
                .foregroundColor(.white.opacity(0.4))
                .tracking(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color.white.opacity(0.06))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .cornerRadius(10)
    }
}
