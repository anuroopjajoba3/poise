import torch
import coremltools as ct
import torch.nn as nn
import numpy as np

class PoseClassifier(nn.Module):
    def __init__(self, input_size, num_classes):
        super().__init__()
        self.network = nn.Sequential(
            nn.Linear(input_size, 256), nn.BatchNorm1d(256),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(256, 128), nn.BatchNorm1d(128),
            nn.ReLU(), nn.Dropout(0.3),
            nn.Linear(128, 64), nn.ReLU(),
            nn.Linear(64, 5)
        )
    def forward(self, x):
        return self.network(x)

print("Loading PyTorch model...")
checkpoint = torch.load("backend/ml/models/best_model.pt", weights_only=False)
classes = list(checkpoint['label_encoder_classes'])
print(f"Classes: {classes}")

model = PoseClassifier(132, len(classes))
model.load_state_dict(checkpoint['model_state_dict'])
model.eval()

print("Tracing model...")
example = torch.FloatTensor(np.random.rand(1, 132))
traced = torch.jit.trace(model, example)

print("Converting to CoreML...")
mlmodel = ct.convert(
    traced,
    inputs=[ct.TensorType(name="keypoints", shape=(1, 132))],
    outputs=[ct.TensorType(name="logits")],
    compute_units=ct.ComputeUnit.ALL
)

mlmodel.short_description = "Poise Exercise Classifier"
mlmodel.author = "Anuroop Jajoba"
mlmodel.save("PoseClassifier.mlpackage")
print("✅ Saved PoseClassifier.mlpackage")
print(f"Classes order: {classes}")
