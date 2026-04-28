import torch
import mediapipe as mp
import cv2
import mlflow

print(f"PyTorch: {torch.__version__}")
print(f"CUDA available: {torch.cuda.is_available()}")
print(f"MediaPipe: {mp.__version__}")
print(f"OpenCV: {cv2.__version__}")
print(f"MLflow: {mlflow.__version__}")
print("All good!")
