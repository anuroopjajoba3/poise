from roboflow import Roboflow
import os

rf = Roboflow(api_key="omuwpGMivUJyps9lcWso")

os.makedirs("backend/ml/data/exercises", exist_ok=True)

datasets = [
    # (workspace, project, version)
    ("yoga-pose", "yoga-pose-classification-6dv4l", 1),
    ("nicholasess", "yoga-poses-dataset", 1),
    ("joseph-nelson", "push-ups-dqgmr", 3),
    ("gym-exercise-correction", "bicep-curl", 1),
    ("humanarm", "dumbbell-biceps-curl-detection", 1),
    ("final-year-project-uyw4z", "exercise-pose-detection", 1),
    ("areeba-fmpau", "workout-pose-estimation", 1),
]

for workspace, project_name, version in datasets:
    try:
        print(f"\nDownloading {project_name}...")
        project = rf.workspace(workspace).project(project_name)
        project.version(version).download(
            "yolov8",
            location=f"backend/ml/data/exercises/{project_name}"
        )
        print(f"✅ {project_name} downloaded!")
    except Exception as e:
        print(f"⚠️ Skipped {project_name}: {e}")

print("\n🎉 Done!")
