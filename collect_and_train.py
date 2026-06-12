"""
POISE Model Retraining Pipeline
================================
Step 1: Collect pose data from videos/webcam for each exercise
Step 2: Train new model with expanded exercise classes
Step 3: Export to CoreML for iOS

NEW CLASSES (expanded from 5 to 12):
  bicep_curl, deadlift, pushup, yoga (existing)
  squat, shoulder_press, lateral_raise, plank,
  lunge, glute_bridge, tricep_dip, general_workout
"""

import os
import cv2
import numpy as np
import torch
import torch.nn as nn
from torch.utils.data import Dataset, DataLoader
from sklearn.preprocessing import LabelEncoder
from sklearn.model_selection import train_test_split
import mediapipe as mp
import coremltools as ct
import json
import time

# ── CONFIG ────────────────────────────────────────────────────────────────────
NEW_CLASSES = [
    "bicep_curl",
    "deadlift",
    "general_workout",
    "glute_bridge",
    "lateral_raise",
    "lunge",
    "plank",
    "pushup",
    "shoulder_press",
    "squat",
    "tricep_dip",
    "yoga",
]

DATA_DIR = "training_data"        # folder to save collected pose CSVs
MODEL_OUTPUT = "backend/ml/models/best_model_v2.pt"
COREML_OUTPUT = "PoseClassifier_v2.mlpackage"
FRAMES_PER_EXERCISE = 500         # target frames per class
INPUT_SIZE = 132                  # 33 landmarks × 4 (x, y, z, visibility)

os.makedirs(DATA_DIR, exist_ok=True)

# ── MEDIAPIPE SETUP ───────────────────────────────────────────────────────────
mp_pose = mp.solutions.pose
pose = mp_pose.Pose(static_image_mode=False, model_complexity=1,
                    smooth_landmarks=True, min_detection_confidence=0.5,
                    min_tracking_confidence=0.5)

def extract_keypoints(frame):
    """Extract 132 keypoints from a frame using MediaPipe."""
    rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
    result = pose.process(rgb)
    if result.pose_landmarks:
        kp = []
        for lm in result.pose_landmarks.landmark:
            kp.extend([lm.x, lm.y, lm.z, lm.visibility])
        return np.array(kp, dtype=np.float32)
    return None

# ── STEP 1: DATA COLLECTION ───────────────────────────────────────────────────
def collect_from_webcam(exercise_name, target_frames=FRAMES_PER_EXERCISE):
    """
    Live webcam collection.
    Press SPACE to start/stop recording, Q to quit.
    """
    output_file = os.path.join(DATA_DIR, f"{exercise_name}.csv")
    cap = cv2.VideoCapture(0)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)

    collected = []
    recording = False
    print(f"\n📹 Collecting: {exercise_name}")
    print("   SPACE = start/stop recording | Q = done")

    while True:
        ret, frame = cap.read()
        if not ret:
            break
        frame = cv2.flip(frame, 1)
        kp = extract_keypoints(frame)

        status = f"{'🔴 RECORDING' if recording else '⚪ READY'} | {len(collected)}/{target_frames} frames"
        cv2.putText(frame, status, (20, 40), cv2.FONT_HERSHEY_SIMPLEX, 0.8,
                    (0,0,255) if recording else (200,200,200), 2)
        cv2.putText(frame, exercise_name.upper().replace("_"," "), (20, 80),
                    cv2.FONT_HERSHEY_SIMPLEX, 1.2, (255,255,0), 3)
        cv2.imshow("POISE Data Collection", frame)

        if recording and kp is not None:
            collected.append(kp)
            if len(collected) >= target_frames:
                print(f"✅ Collected {len(collected)} frames for {exercise_name}")
                break

        key = cv2.waitKey(1) & 0xFF
        if key == ord(' '):
            recording = not recording
        elif key == ord('q'):
            break

    cap.release()
    cv2.destroyAllWindows()

    if collected:
        data = np.array(collected)
        np.savetxt(output_file, data, delimiter=',')
        print(f"💾 Saved {len(collected)} samples → {output_file}")
        return len(collected)
    return 0


def collect_from_video(exercise_name, video_path):
    """Extract pose data from an existing video file."""
    output_file = os.path.join(DATA_DIR, f"{exercise_name}.csv")
    cap = cv2.VideoCapture(video_path)
    collected = []

    while True:
        ret, frame = cap.read()
        if not ret:
            break
        kp = extract_keypoints(frame)
        if kp is not None:
            collected.append(kp)

    cap.release()
    if collected:
        data = np.array(collected)
        # Append to existing if file exists
        if os.path.exists(output_file):
            existing = np.loadtxt(output_file, delimiter=',')
            data = np.vstack([existing, data])
        np.savetxt(output_file, data, delimiter=',')
        print(f"✅ {exercise_name}: {len(collected)} frames from video → {output_file}")
        return len(collected)
    return 0


# ── STEP 2: LOAD DATASET ──────────────────────────────────────────────────────
def load_dataset():
    """Load all collected CSV files into X, y arrays."""
    X, y = [], []
    found = []
    missing = []

    for cls in NEW_CLASSES:
        csv_path = os.path.join(DATA_DIR, f"{cls}.csv")
        if os.path.exists(csv_path):
            data = np.loadtxt(csv_path, delimiter=',')
            if data.ndim == 1:
                data = data.reshape(1, -1)
            X.append(data)
            y.extend([cls] * len(data))
            found.append(f"  ✅ {cls}: {len(data)} samples")
        else:
            missing.append(f"  ❌ {cls}: NO DATA — collect this first!")

    print("\n📊 Dataset Status:")
    for s in found: print(s)
    for s in missing: print(s)

    if not X:
        raise ValueError("No training data found! Run collect_from_webcam() first.")

    return np.vstack(X).astype(np.float32), np.array(y)


# ── STEP 3: MODEL ─────────────────────────────────────────────────────────────
class PoseClassifier(nn.Module):
    def __init__(self, input_size, num_classes):
        super().__init__()
        self.network = nn.Sequential(
            nn.Linear(input_size, 512), nn.BatchNorm1d(512),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(512, 256), nn.BatchNorm1d(256),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(256, 128), nn.BatchNorm1d(128),
            nn.ReLU(), nn.Dropout(0.2),
            nn.Linear(128, 64), nn.ReLU(),
            nn.Linear(64, num_classes)
        )
    def forward(self, x):
        return self.network(x)


class PoseDataset(Dataset):
    def __init__(self, X, y):
        self.X = torch.FloatTensor(X)
        self.y = torch.LongTensor(y)
    def __len__(self): return len(self.X)
    def __getitem__(self, i): return self.X[i], self.y[i]


# ── STEP 4: TRAIN ─────────────────────────────────────────────────────────────
def train_model(epochs=80, batch_size=64, lr=0.001):
    print("\n🏋️ Loading dataset...")
    X, y_str = load_dataset()

    le = LabelEncoder()
    y = le.fit_transform(y_str)
    classes = list(le.classes_)
    num_classes = len(classes)
    print(f"\n📦 Classes ({num_classes}): {classes}")
    print(f"📐 Total samples: {len(X)}")

    X_train, X_val, y_train, y_val = train_test_split(
        X, y, test_size=0.2, random_state=42, stratify=y)

    train_loader = DataLoader(PoseDataset(X_train, y_train),
                              batch_size=batch_size, shuffle=True)
    val_loader = DataLoader(PoseDataset(X_val, y_val),
                            batch_size=batch_size)

    model = PoseClassifier(INPUT_SIZE, num_classes)
    optimizer = torch.optim.AdamW(model.parameters(), lr=lr, weight_decay=1e-4)
    scheduler = torch.optim.lr_scheduler.CosineAnnealingLR(optimizer, T_max=epochs)
    criterion = nn.CrossEntropyLoss()

    best_val_acc = 0
    print("\n🚀 Training...\n")

    for epoch in range(1, epochs + 1):
        # Train
        model.train()
        train_loss, train_correct = 0, 0
        for xb, yb in train_loader:
            optimizer.zero_grad()
            out = model(xb)
            loss = criterion(out, yb)
            loss.backward()
            optimizer.step()
            train_loss += loss.item()
            train_correct += (out.argmax(1) == yb).sum().item()

        # Validate
        model.eval()
        val_correct = 0
        with torch.no_grad():
            for xb, yb in val_loader:
                out = model(xb)
                val_correct += (out.argmax(1) == yb).sum().item()

        train_acc = train_correct / len(X_train)
        val_acc = val_correct / len(X_val)
        scheduler.step()

        if epoch % 10 == 0 or epoch == 1:
            print(f"Epoch {epoch:3d} | loss: {train_loss/len(train_loader):.3f} | "
                  f"train: {train_acc:.1%} | val: {val_acc:.1%}")

        if val_acc > best_val_acc:
            best_val_acc = val_acc
            os.makedirs(os.path.dirname(MODEL_OUTPUT), exist_ok=True)
            torch.save({
                'model_state_dict': model.state_dict(),
                'label_encoder_classes': np.array(classes),
                'val_accuracy': val_acc,
                'num_classes': num_classes,
            }, MODEL_OUTPUT)

    print(f"\n✅ Best val accuracy: {best_val_acc:.1%}")
    print(f"💾 Model saved → {MODEL_OUTPUT}")
    return model, classes


# ── STEP 5: EXPORT TO COREML ──────────────────────────────────────────────────
def export_to_coreml(model_path=MODEL_OUTPUT, output_path=COREML_OUTPUT):
    print("\n📱 Exporting to CoreML...")
    checkpoint = torch.load(model_path, weights_only=False)
    classes = list(checkpoint['label_encoder_classes'])
    num_classes = len(classes)

    model = PoseClassifier(INPUT_SIZE, num_classes)
    model.load_state_dict(checkpoint['model_state_dict'])
    model.eval()

    # Trace with dummy input
    dummy = torch.zeros(1, INPUT_SIZE)
    traced = torch.jit.trace(model, dummy)

    # Convert to CoreML
    mlmodel = ct.convert(
        traced,
        inputs=[ct.TensorType(name="keypoints", shape=(1, INPUT_SIZE))],
        outputs=[ct.TensorType(name="logits")],
        compute_units=ct.ComputeUnit.ALL,
    )

    mlmodel.save(output_path)
    print(f"✅ CoreML model saved → {output_path}")
    print(f"   Classes: {classes}")
    print(f"\n👉 Copy {output_path} to your Xcode project and replace PoseClassifier.mlpackage")


# ── MAIN: COLLECTION MODE ─────────────────────────────────────────────────────
if __name__ == "__main__":
    import sys

    if len(sys.argv) < 2:
        print("""
POISE Retraining Pipeline
=========================
Usage:
  python collect_and_train.py collect <exercise_name>   # webcam collection
  python collect_and_train.py video <exercise> <path>   # from video file
  python collect_and_train.py train                     # train model
  python collect_and_train.py export                    # export to CoreML
  python collect_and_train.py all                       # train + export

Examples:
  python collect_and_train.py collect squat
  python collect_and_train.py collect pushup
  python collect_and_train.py video squat ~/videos/squat.mp4
  python collect_and_train.py train
  python collect_and_train.py export

Available classes to collect:
""")
        for cls in NEW_CLASSES:
            csv_path = os.path.join(DATA_DIR, f"{cls}.csv")
            status = "✅" if os.path.exists(csv_path) else "❌"
            print(f"  {status} {cls}")
        sys.exit(0)

    cmd = sys.argv[1]

    if cmd == "collect":
        if len(sys.argv) < 3:
            print("Usage: python collect_and_train.py collect <exercise_name>")
            sys.exit(1)
        exercise = sys.argv[2]
        if exercise not in NEW_CLASSES:
            print(f"❌ Unknown exercise: {exercise}")
            print(f"   Valid: {NEW_CLASSES}")
            sys.exit(1)
        collect_from_webcam(exercise)

    elif cmd == "video":
        if len(sys.argv) < 4:
            print("Usage: python collect_and_train.py video <exercise> <video_path>")
            sys.exit(1)
        collect_from_video(sys.argv[2], sys.argv[3])

    elif cmd == "train":
        train_model()

    elif cmd == "export":
        export_to_coreml()

    elif cmd == "all":
        train_model()
        export_to_coreml()

    else:
        print(f"Unknown command: {cmd}")
