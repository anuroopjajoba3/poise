import mediapipe as mp
import cv2
import pandas as pd
import numpy as np
import os
import urllib.request

# Download model if needed
model_path = "pose_landmarker.task"
if not os.path.exists(model_path):
    print("Downloading pose model...")
    urllib.request.urlretrieve(
        "https://storage.googleapis.com/mediapipe-models/pose_landmarker/pose_landmarker_heavy/float16/1/pose_landmarker_heavy.task",
        model_path
    )
    print("Model downloaded!")

BaseOptions = mp.tasks.BaseOptions
PoseLandmarker = mp.tasks.vision.PoseLandmarker
PoseLandmarkerOptions = mp.tasks.vision.PoseLandmarkerOptions
VisionRunningMode = mp.tasks.vision.RunningMode

# Map folder names to exercise labels
EXERCISE_LABELS = {
    "yoga-pose-frxyl": "yoga",
    "push-fsmik": "pushup",
    "deadlift-z3gij": "deadlift",
    "bicep-curl": "bicep_curl",
    "dumbbell-biceps-curl-detection": "bicep_curl",
    "workout-pose-estimation": "general_workout",
    "exercise-pose-detection": "general_exercise",
}

def extract_keypoints(image_path, landmarker):
    """Extract 33 keypoints from image. Returns list of 132 values or None."""
    image = cv2.imread(image_path)
    if image is None:
        return None

    image_rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
    mp_image = mp.Image(
        image_format=mp.ImageFormat.SRGB,
        data=image_rgb
    )

    results = landmarker.detect(mp_image)

    if not results.pose_landmarks:
        return None

    keypoints = []
    for landmark in results.pose_landmarks[0]:
        keypoints.extend([
            landmark.x,
            landmark.y,
            landmark.z,
            landmark.visibility
        ])

    return keypoints  # 33 x 4 = 132 features

def process_all_datasets():
    data = []
    exercises_dir = "backend/ml/data/exercises"

    options = PoseLandmarkerOptions(
        base_options=BaseOptions(model_asset_path=model_path),
        running_mode=VisionRunningMode.IMAGE
    )

    with PoseLandmarker.create_from_options(options) as landmarker:
        for folder in os.listdir(exercises_dir):
            label = EXERCISE_LABELS.get(folder)
            if not label:
                continue

            folder_path = os.path.join(exercises_dir, folder)
            images = []

            # Find all images recursively
            for root, dirs, files in os.walk(folder_path):
                for f in files:
                    if f.lower().endswith(('.jpg', '.jpeg', '.png')):
                        images.append(os.path.join(root, f))

            print(f"\nProcessing {folder} ({len(images)} images) -> label: {label}")

            success = 0
            for img_path in images:
                keypoints = extract_keypoints(img_path, landmarker)
                if keypoints:
                    row = keypoints + [label]
                    data.append(row)
                    success += 1

            print(f"  ✅ Extracted {success}/{len(images)} poses")

    # Create column names
    columns = []
    for i in range(33):
        columns.extend([f"x{i}", f"y{i}", f"z{i}", f"v{i}"])
    columns.append("label")

    df = pd.DataFrame(data, columns=columns)
    output_path = "backend/ml/data/keypoints.csv"
    df.to_csv(output_path, index=False)

    print(f"\n🎉 Done! Saved {len(df)} poses to {output_path}")
    print(f"\nLabel distribution:")
    print(df['label'].value_counts())

if __name__ == "__main__":
    process_all_datasets()
