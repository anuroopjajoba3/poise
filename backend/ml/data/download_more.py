from roboflow import Roboflow
import os

rf = Roboflow(api_key="omuwpGMivUJyps9lcWso")

os.makedirs("backend/ml/data/exercises", exist_ok=True)

datasets = [
    ("yoga-pose-jbktt", "yoga-pose-classification", 1),
    ("david-lee-bcepd", "push-up-counter", 1),
    ("pose-estimation-mwx8z", "squat-detection", 1),
    ("huskiehockey", "plank-detection", 1),
    ("roboflow-100", "squats-1", 1),
    ("roboflow-100", "yoga-poses-a8k9j", 1),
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
