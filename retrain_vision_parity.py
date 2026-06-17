"""
POISE — Vision-parity retraining
================================
Retrains the exercise classifier on EXACTLY the data the iPhone can provide.

Why: training data came from MediaPipe (33 landmarks, x/y/z/visibility).
The iPhone uses Apple Vision, which gives only 17 of those landmarks and
no z (depth). The deployed model was relying on features that are always
zero in production. This script zeroes those same features in training so
the model learns from what the phone actually sees.

Run from the repo root:
    python retrain_vision_parity.py

Needs: backend/ml/data/keypoints.csv  (created by extract_keypoints.py)
Outputs:
    backend/ml/models/best_model_vision.pt
    PoseClassifier.mlpackage  (overwrites — drop into Xcode and rebuild)
"""

import os
import sys
import numpy as np
import pandas as pd
import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import Dataset, DataLoader
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import classification_report, confusion_matrix

# ── Config ────────────────────────────────────────────────────────────────────
CSV_PATH   = "backend/ml/data/keypoints.csv"
MODEL_OUT  = "backend/ml/models/best_model_vision.pt"
COREML_OUT = "PoseClassifier.mlpackage"
EPOCHS     = 60
PATIENCE   = 12

# MediaPipe landmark indices Apple Vision CAN provide
# (matches mediaPipeSlot in CameraManager.swift)
VISION_LANDMARKS = {0, 2, 5, 7, 8, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28}

device = torch.device("mps" if torch.backends.mps.is_available() else "cpu")
print(f"Using device: {device}")

# ── Load data ─────────────────────────────────────────────────────────────────
if not os.path.exists(CSV_PATH):
    sys.exit(f"❌ {CSV_PATH} not found. Run backend/ml/training/extract_keypoints.py first.")

df = pd.read_csv(CSV_PATH)
df = df[df["label"].map(df["label"].value_counts()) >= 50]
print(f"Using {len(df)} poses\n{df['label'].value_counts()}")

le = LabelEncoder()
y = le.fit_transform(df["label"])
X = df.drop(columns=["label"]).values.astype(np.float32)
X = np.nan_to_num(X, nan=0.0)
assert X.shape[1] == 132, f"Expected 132 features, got {X.shape[1]}"
print(f"Classes: {list(le.classes_)}")

# ── Vision-parity transform ───────────────────────────────────────────────────
def vision_parity(X):
    """Zero out everything the iPhone can't see: z for all landmarks,
    and entire x/y/z/visibility quads for non-Vision landmarks."""
    X = X.copy()
    for lm in range(33):
        base = lm * 4
        if lm in VISION_LANDMARKS:
            X[:, base + 2] = 0.0                       # no depth from Vision
        else:
            X[:, base:base + 4] = 0.0                  # landmark absent entirely
    return X

X = vision_parity(X)

# ── Split ─────────────────────────────────────────────────────────────────────
X_train, X_test, y_train, y_test = train_test_split(X, y, test_size=0.2, random_state=42, stratify=y)
X_train, X_val, y_train, y_val = train_test_split(X_train, y_train, test_size=0.2, random_state=42, stratify=y_train)
print(f"Train: {len(X_train)}, Val: {len(X_val)}, Test: {len(X_test)}")

# ── Dataset with train-time augmentation ──────────────────────────────────────
class PoseDataset(Dataset):
    """Augmentation (train only) simulates real phone conditions:
    - small x/y jitter (Vision and MediaPipe localize joints slightly differently)
    - random landmark dropout (occlusion: furniture, loose clothing, edge of frame)
    """
    def __init__(self, X, y, augment=False):
        self.X = torch.FloatTensor(X)
        self.y = torch.LongTensor(y)
        self.augment = augment

    def __len__(self):
        return len(self.X)

    def __getitem__(self, idx):
        x = self.X[idx].clone()
        if self.augment:
            for lm in VISION_LANDMARKS:
                base = lm * 4
                if x[base + 3] > 0:                       # landmark present
                    if torch.rand(1).item() < 0.07:       # occlusion dropout
                        x[base:base + 4] = 0.0
                    else:                                  # coordinate jitter
                        x[base]     += torch.randn(1).item() * 0.01
                        x[base + 1] += torch.randn(1).item() * 0.01
        return x, self.y[idx]

train_loader = DataLoader(PoseDataset(X_train, y_train, augment=True), batch_size=32, shuffle=True)
val_loader   = DataLoader(PoseDataset(X_val, y_val), batch_size=32)
test_loader  = DataLoader(PoseDataset(X_test, y_test), batch_size=32)

# ── Model (same architecture as before — Swift code stays unchanged) ─────────
class PoseClassifier(nn.Module):
    def __init__(self, input_size, num_classes):
        super().__init__()
        self.network = nn.Sequential(
            nn.Linear(input_size, 256), nn.BatchNorm1d(256),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(256, 128), nn.BatchNorm1d(128),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(128, 64), nn.ReLU(),
            nn.Linear(64, num_classes),
        )
    def forward(self, x):
        return self.network(x)

num_classes = len(le.classes_)
model = PoseClassifier(132, num_classes).to(device)

class_counts = np.bincount(y_train)
class_weights = (1.0 / class_counts)
class_weights = class_weights / class_weights.sum()
criterion = nn.CrossEntropyLoss(weight=torch.FloatTensor(class_weights).to(device))
optimizer = optim.Adam(model.parameters(), lr=1e-3)
scheduler = optim.lr_scheduler.ReduceLROnPlateau(optimizer, patience=4)

# ── Train ─────────────────────────────────────────────────────────────────────
def run_epoch(loader, train=False):
    model.train() if train else model.eval()
    total_loss, correct, n = 0.0, 0, 0
    with torch.set_grad_enabled(train):
        for xb, yb in loader:
            xb, yb = xb.to(device), yb.to(device)
            out = model(xb)
            loss = criterion(out, yb)
            if train:
                optimizer.zero_grad()
                loss.backward()
                optimizer.step()
            total_loss += loss.item() * len(xb)
            correct += (out.argmax(1) == yb).sum().item()
            n += len(xb)
    return total_loss / n, correct / n

os.makedirs(os.path.dirname(MODEL_OUT), exist_ok=True)
best_val_acc, patience_counter = 0.0, 0

print("\nTraining (Vision-parity data)...")
for epoch in range(EPOCHS):
    _, train_acc = run_epoch(train_loader, train=True)
    val_loss, val_acc = run_epoch(val_loader)
    scheduler.step(val_loss)
    if (epoch + 1) % 5 == 0:
        print(f"Epoch {epoch+1}/{EPOCHS} | Train: {train_acc:.3f} | Val: {val_acc:.3f}")
    if val_acc > best_val_acc:
        best_val_acc = val_acc
        torch.save({
            "model_state_dict": model.state_dict(),
            "label_encoder_classes": le.classes_,
            "input_size": 132,
            "num_classes": num_classes,
        }, MODEL_OUT)
        patience_counter = 0
    else:
        patience_counter += 1
        if patience_counter >= PATIENCE:
            print(f"Early stopping at epoch {epoch+1}")
            break

# ── Evaluate ──────────────────────────────────────────────────────────────────
checkpoint = torch.load(MODEL_OUT, weights_only=False)
model.load_state_dict(checkpoint["model_state_dict"])
model.eval()

all_preds, all_labels = [], []
with torch.no_grad():
    for xb, yb in test_loader:
        all_preds.extend(model(xb.to(device)).argmax(1).cpu().numpy())
        all_labels.extend(yb.numpy())

print("\n=== Test results on Vision-parity data (what the phone will see) ===")
print(classification_report(all_labels, all_preds, target_names=le.classes_))
print("Confusion matrix (rows=true, cols=pred):")
print(pd.DataFrame(confusion_matrix(all_labels, all_preds),
                   index=le.classes_, columns=le.classes_))

# ── Convert to CoreML ────────────────────────────────────────────────────────
print("\nConverting to CoreML...")
try:
    import coremltools as ct
except ImportError:
    sys.exit("❌ pip install coremltools — then re-run, or run convert_to_coreml.py "
             f"after pointing it at {MODEL_OUT}")

model_cpu = PoseClassifier(132, num_classes)
model_cpu.load_state_dict(checkpoint["model_state_dict"])
model_cpu.eval()
traced = torch.jit.trace(model_cpu, torch.zeros(1, 132))
mlmodel = ct.convert(
    traced,
    inputs=[ct.TensorType(name="keypoints", shape=(1, 132))],
    outputs=[ct.TensorType(name="logits")],
    compute_units=ct.ComputeUnit.ALL,
)
mlmodel.short_description = "Poise Exercise Classifier (Vision-parity)"
mlmodel.author = "Anuroop Jajoba"
mlmodel.save(COREML_OUT)

print(f"\n✅ Done. Best val acc: {best_val_acc:.3f}")
print(f"   Model: {MODEL_OUT}")
print(f"   CoreML: {COREML_OUT} — replace it in Xcode and rebuild.")
print(f"   Class order: {list(le.classes_)} — must match coreMLClasses in CameraManager.swift")
