import pandas as pd
import numpy as np
import torch
import torch.nn as nn
import torch.optim as optim
from torch.utils.data import Dataset, DataLoader
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import LabelEncoder
from sklearn.metrics import classification_report
import mlflow
import mlflow.pytorch
import os

# Use Apple MPS GPU
device = torch.device("mps" if torch.backends.mps.is_available() else "cpu")
print(f"Using device: {device}")

# Load data
print("Loading keypoints data...")
df = pd.read_csv("backend/ml/data/keypoints.csv")

# Remove classes with too few samples
df = df[df['label'].map(df['label'].value_counts()) >= 50]
print(f"\nUsing {len(df)} poses after filtering")
print(df['label'].value_counts())

# Encode labels
le = LabelEncoder()
df['label_encoded'] = le.fit_transform(df['label'])
print(f"\nClasses: {list(le.classes_)}")

# Features and labels
X = df.drop(['label', 'label_encoded'], axis=1).values.astype(np.float32)
y = df['label_encoded'].values

# Replace NaN with 0
X = np.nan_to_num(X, nan=0.0)

# Train/val/test split
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.2, random_state=42, stratify=y
)
X_train, X_val, y_train, y_val = train_test_split(
    X_train, y_train, test_size=0.2, random_state=42, stratify=y_train
)

print(f"\nTrain: {len(X_train)}, Val: {len(X_val)}, Test: {len(X_test)}")

# Dataset class
class PoseDataset(Dataset):
    def __init__(self, X, y):
        self.X = torch.FloatTensor(X)
        self.y = torch.LongTensor(y)

    def __len__(self):
        return len(self.X)

    def __getitem__(self, idx):
        return self.X[idx], self.y[idx]

# DataLoaders
train_dataset = PoseDataset(X_train, y_train)
val_dataset = PoseDataset(X_val, y_val)
test_dataset = PoseDataset(X_test, y_test)

train_loader = DataLoader(train_dataset, batch_size=32, shuffle=True)
val_loader = DataLoader(val_dataset, batch_size=32)
test_loader = DataLoader(test_dataset, batch_size=32)

# Model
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
            nn.Linear(64, num_classes)
        )

    def forward(self, x):
        return self.network(x)

# Class weights to handle imbalance
class_counts = np.bincount(y_train)
class_weights = 1.0 / class_counts
class_weights = class_weights / class_weights.sum()
class_weights_tensor = torch.FloatTensor(class_weights).to(device)

# Initialize model
num_classes = len(le.classes_)
model = PoseClassifier(X.shape[1], num_classes).to(device)
criterion = nn.CrossEntropyLoss(weight=class_weights_tensor)
optimizer = optim.Adam(model.parameters(), lr=0.001)
scheduler = optim.lr_scheduler.ReduceLROnPlateau(optimizer, patience=5)

# Training
def train_epoch(model, loader, optimizer, criterion):
    model.train()
    total_loss, correct = 0, 0
    for X_batch, y_batch in loader:
        X_batch, y_batch = X_batch.to(device), y_batch.to(device)
        optimizer.zero_grad()
        outputs = model(X_batch)
        loss = criterion(outputs, y_batch)
        loss.backward()
        optimizer.step()
        total_loss += loss.item()
        correct += (outputs.argmax(1) == y_batch).sum().item()
    return total_loss/len(loader), correct/len(loader.dataset)

def evaluate(model, loader, criterion):
    model.eval()
    total_loss, correct = 0, 0
    with torch.no_grad():
        for X_batch, y_batch in loader:
            X_batch, y_batch = X_batch.to(device), y_batch.to(device)
            outputs = model(X_batch)
            loss = criterion(outputs, y_batch)
            total_loss += loss.item()
            correct += (outputs.argmax(1) == y_batch).sum().item()
    return total_loss/len(loader), correct/len(loader.dataset)

# MLflow tracking
mlflow.set_experiment("poise-pose-classifier")

with mlflow.start_run():
    mlflow.log_param("model", "PoseClassifier")
    mlflow.log_param("input_size", X.shape[1])
    mlflow.log_param("num_classes", num_classes)
    mlflow.log_param("classes", list(le.classes_))
    mlflow.log_param("train_size", len(X_train))
    mlflow.log_param("epochs", 50)

    best_val_acc = 0
    patience_counter = 0

    print("\nTraining started...")
    for epoch in range(50):
        train_loss, train_acc = train_epoch(model, train_loader, optimizer, criterion)
        val_loss, val_acc = evaluate(model, val_loader, criterion)
        scheduler.step(val_loss)

        mlflow.log_metric("train_loss", train_loss, step=epoch)
        mlflow.log_metric("train_acc", train_acc, step=epoch)
        mlflow.log_metric("val_loss", val_loss, step=epoch)
        mlflow.log_metric("val_acc", val_acc, step=epoch)

        if (epoch + 1) % 5 == 0:
            print(f"Epoch {epoch+1}/50 | Train: {train_acc:.3f} | Val: {val_acc:.3f}")

        # Save best model
        if val_acc > best_val_acc:
            best_val_acc = val_acc
            torch.save({
                'model_state_dict': model.state_dict(),
                'label_encoder_classes': le.classes_,
                'input_size': X.shape[1],
                'num_classes': num_classes,
            }, "backend/ml/models/best_model.pt")
            patience_counter = 0
        else:
            patience_counter += 1

        if patience_counter >= 10:
            print(f"Early stopping at epoch {epoch+1}")
            break

    # Final evaluation
    print("\nFinal Test Evaluation:")
    checkpoint = torch.load("backend/ml/models/best_model.pt", weights_only=False)
    model.load_state_dict(checkpoint['model_state_dict'])

    all_preds, all_labels = [], []
    model.eval()
    with torch.no_grad():
        for X_batch, y_batch in test_loader:
            X_batch = X_batch.to(device)
            outputs = model(X_batch)
            all_preds.extend(outputs.argmax(1).cpu().numpy())
            all_labels.extend(y_batch.numpy())

    report = classification_report(all_labels, all_preds,
                                   target_names=le.classes_)
    print(report)
    mlflow.log_metric("best_val_acc", best_val_acc)
    mlflow.log_text(report, "classification_report.txt")
    mlflow.pytorch.log_model(model, "model")

print("\n✅ Training complete! Model saved to backend/ml/models/best_model.pt")
