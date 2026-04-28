from roboflow import Roboflow
import os

rf = Roboflow(api_key="omuwpGMivUJyps9lcWso")

os.makedirs("backend/ml/data/exercises", exist_ok=True)

datasets = [
    ("suryansh", "yoga-pose-frxyl", 1),
    ("sss-fjvsv", "push-fsmik", 1),
    ("damario-denny", "deadlift-z3gij", 1),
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
