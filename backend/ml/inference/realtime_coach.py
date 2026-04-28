import mediapipe as mp
import cv2
import torch
import torch.nn as nn
import numpy as np
import urllib.request
import os
import time
import pyttsx3
from sklearn.preprocessing import LabelEncoder
import sys, os; sys.path.insert(0, os.path.dirname(__file__)); from angle_calculator import analyze_pose

# Load pose model
model_path = "pose_landmarker.task"
if not os.path.exists(model_path):
    print("Downloading pose model...")
    urllib.request.urlretrieve(
        "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/1/pose_landmarker_heavy.task",
        model_path
    )

# PyTorch classifier
class PoseClassifier(nn.Module):
    def __init__(self, input_size, num_classes):
        super(PoseClassifier, self).__init__()
        self.network = nn.Sequential(
            nn.Linear(input_size, 256),
            nn.BatchNorm1d(256),
            nn.ReLU(),
            nn.Dropout(0.3),
            nn.Linear(256, 128),
            nn.BatchNorm1d(128),
            nn.ReLU(),
            nn.Dropout(0.3),
            nn.Linear(128, 64),
            nn.ReLU(),
            nn.Linear(64, 5)
        )

    def forward(self, x):
        return self.network(x)

# Load trained model
print("Loading trained classifier...")
checkpoint = torch.load(
    "backend/ml/models/best_model.pt",
    weights_only=False
)
classes = checkpoint['label_encoder_classes']
classifier = PoseClassifier(132, len(classes))
classifier.load_state_dict(checkpoint['model_state_dict'])
classifier.eval()
print(f"✅ Classifier loaded! Classes: {list(classes)}")

# Voice engine
engine = pyttsx3.init()
engine.setProperty('rate', 150)
last_feedback_time = 0
last_feedback_msg = ""

def speak(text):
    """Speak feedback with cooldown to avoid spamming."""
    global last_feedback_time, last_feedback_msg
    now = time.time()
    if now - last_feedback_time > 4 and text != last_feedback_msg:
        engine.say(text)
        engine.runAndWait()
        last_feedback_time = now
        last_feedback_msg = text

def classify_exercise(keypoints_flat):
    """Classify exercise from keypoints."""
    x = torch.FloatTensor(keypoints_flat).unsqueeze(0)
    with torch.no_grad():
        output = classifier(x)
        probs = torch.softmax(output, dim=1)
        confidence, predicted = torch.max(probs, 1)
    return classes[predicted.item()], confidence.item()

def draw_skeleton(frame, landmarks):
    """Draw skeleton on frame."""
    h, w = frame.shape[:2]
    connections = [
        (11,12),(11,13),(13,15),(12,14),(14,16),
        (11,23),(12,24),(23,24),(23,25),(24,26),
        (25,27),(26,28)
    ]
    for start, end in connections:
        x1 = int(landmarks[start].x * w)
        y1 = int(landmarks[start].y * h)
        x2 = int(landmarks[end].x * w)
        y2 = int(landmarks[end].y * h)
        cv2.line(frame, (x1,y1), (x2,y2), (0, 200, 255), 2)

    for lm in landmarks:
        cx, cy = int(lm.x * w), int(lm.y * h)
        cv2.circle(frame, (cx, cy), 5, (0, 255, 0), -1)

def run_coach():
    """Main real-time coaching loop."""
    BaseOptions = mp.tasks.BaseOptions
    PoseLandmarker = mp.tasks.vision.PoseLandmarker
    PoseLandmarkerOptions = mp.tasks.vision.PoseLandmarkerOptions
    VisionRunningMode = mp.tasks.vision.RunningMode

    options = PoseLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=model_path),
        running_mode=VisionRunningMode.IMAGE
    )

    cap = cv2.VideoCapture(0)
    cv2.namedWindow('Poise Coach', cv2.WINDOW_NORMAL)
    cv2.resizeWindow('Poise Coach', 800, 600)

    print("\n🏋️ Poise Coach started! Press 'q' to quit")

    with PoseLandmarker.create_from_options(options) as landmarker:
        while cap.isOpened():
            ret, frame = cap.read()
            if not ret:
                break

            mp_image = mp.Image(
                image_format=mp.ImageFormat.SRGB,
                data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            )

            results = landmarker.detect(mp_image)

            if results.pose_landmarks:
                landmarks = results.pose_landmarks[0]

                # Draw skeleton
                draw_skeleton(frame, landmarks)

                # Extract keypoints
                keypoints = []
                for lm in landmarks:
                    keypoints.extend([lm.x, lm.y, lm.z, lm.visibility])

                # Classify exercise
                exercise, confidence = classify_exercise(keypoints)

                # Analyze form
                is_correct, feedback, angles = analyze_pose(exercise, landmarks)

                # Voice feedback
                if feedback:
                    speak(feedback[0])

                # Display info on screen
                color = (0, 255, 0) if is_correct else (0, 0, 255)
                cv2.putText(frame,
                    f"Exercise: {exercise} ({confidence:.0%})",
                    (10, 35), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (255, 255, 255), 2)
                cv2.putText(frame,
                    f"Form: {'✓ Good' if is_correct else '✗ Fix form'}",
                    (10, 70), cv2.FONT_HERSHEY_SIMPLEX, 0.8, color, 2)
                cv2.putText(frame,
                    f"{feedback[0] if feedback else ''}",
                    (10, 105), cv2.FONT_HERSHEY_SIMPLEX, 0.7, color, 2)

                # Show angles
                y_pos = 140
                for key, val in angles.items():
                    cv2.putText(frame,
                        f"{key}: {val}°",
                        (10, y_pos), cv2.FONT_HERSHEY_SIMPLEX,
                        0.6, (200, 200, 200), 1)
                    y_pos += 30
            else:
                cv2.putText(frame,
                    "No pose detected - move into frame",
                    (10, 35), cv2.FONT_HERSHEY_SIMPLEX,
                    0.8, (0, 0, 255), 2)

            cv2.imshow('Poise Coach', frame)

            if cv2.waitKey(5) & 0xFF == ord('q'):
                break

    cap.release()
    cv2.destroyAllWindows()
    print("Coach stopped.")

if __name__ == "__main__":
    run_coach()
