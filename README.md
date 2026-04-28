# Poise — AI Fitness Coach

Real-time AI-powered home fitness coaching iOS app built with SwiftUI, CoreML, and Apple Vision Framework.

## What it does

- Live pose detection — Apple Vision Framework detects 19 body joints in real time
- AI exercise recognition — CoreML on-device classifier (98% accuracy, trained on 4,500+ poses)
- Automatic rep counting — joint angle calculation triggers rep counts
- Voice coaching — AVSpeechSynthesizer gives real-time form feedback
- Progress tracking — streak, weekly volume, muscle focus
- 50+ exercises — bodyweight, dumbbells, and 25 yoga asanas

## Tech Stack

| Layer | Technology |
|-------|-----------|
| iOS App | Swift, SwiftUI, AVFoundation |
| Pose Detection | Apple Vision Framework |
| ML Inference | CoreML (on-device, no internet needed) |
| ML Training | PyTorch, MediaPipe, scikit-learn |
| Backend | FastAPI, Python |
| Experiment Tracking | MLflow |

## ML Model

- Architecture: PyTorch MLP (132 keypoint features → 5 exercise classes)
- Classes: bicep_curl, deadlift, general_workout, pushup, yoga
- Accuracy: 98% on held-out test set
- Deployment: Converted to CoreML .mlpackage for on-device inference

## Project Structure
poise/
├── Poise/
│   ├── PoiseApp.swift          # All screens (SwiftUI)
│   └── CameraManager.swift     # Camera + Vision + CoreML pipeline
├── backend/
│   └── ml/
│       ├── training/
│       │   ├── train_classifier.py     # PyTorch model training
│       │   └── extract_keypoints.py    # MediaPipe keypoint extraction
│       └── inference/
│           ├── angle_calculator.py     # Joint angle calculation
│           └── realtime_coach.py       # Real-time form feedback
├── convert_to_coreml.py        # PyTorch to CoreML conversion
├── poise_main.py               # Desktop demo (Python + OpenCV)
└── poise_ui.py                 # Desktop UI (Tkinter)

## Running the iOS App

1. Open Poise/Poise.xcodeproj in Xcode
2. Add PoseClassifier.mlpackage to the project
3. Set your Apple ID as the signing team
4. Run on a real iPhone (camera required)

## Author

Anuroop Jajoba
- LinkedIn: linkedin.com/in/anuroop-jajoba-4487031a2
- GitHub: github.com/anuroopjajoba3