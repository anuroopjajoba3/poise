"""
POISE — Real camera integration
Wires MediaPipe + PyTorch into the premium UI
"""

import sys
import time
import threading
import torch
import torch.nn as nn
import mediapipe as mp
import cv2
import numpy as np
from PIL import Image, ImageTk
import tkinter as tk
import pyttsx3

sys.path.insert(0, 'backend/ml/inference')
from angle_calculator import analyze_pose
from poise_ui import PoiseApp

# ── Classifier ────────────────────────────────────────────────────────────────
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

print("Loading model...")
checkpoint = torch.load("backend/ml/models/best_model.pt", weights_only=False)
classes = checkpoint['label_encoder_classes']
classifier = PoseClassifier(132, len(classes))
classifier.load_state_dict(checkpoint['model_state_dict'])
classifier.eval()
print(f"✅ Model loaded: {list(classes)}")

# ── MediaPipe ─────────────────────────────────────────────────────────────────
model_path = "pose_landmarker.task"
options = mp.tasks.vision.PoseLandmarkerOptions(
    base_options=mp.tasks.BaseOptions(model_asset_path=model_path),
    running_mode=mp.tasks.vision.RunningMode.IMAGE
)

# ── Rep counter ───────────────────────────────────────────────────────────────
class RepCounter:
    def __init__(self):
        self.count = 0
        self.stage = None

    def update(self, angle):
        if angle > 160:
            self.stage = "down"
        if angle < 70 and self.stage == "down":
            self.stage = "up"
            self.count += 1
        return self.count

rep_counter = RepCounter()

# ── Voice ─────────────────────────────────────────────────────────────────────
voice_engine = pyttsx3.init()
voice_engine.setProperty('rate', 145)
last_speak_time = 0
last_msg = ""

def speak(text):
    global last_speak_time, last_msg
    now = time.time()
    if now - last_speak_time > 4 and text != last_msg:
        threading.Thread(
            target=lambda: (voice_engine.say(text), voice_engine.runAndWait()),
            daemon=True
        ).start()
        last_speak_time = now
        last_msg = text

# ── Helpers ───────────────────────────────────────────────────────────────────
def classify(keypoints):
    x = torch.FloatTensor(keypoints).unsqueeze(0)
    with torch.no_grad():
        out = classifier(x)
        probs = torch.softmax(out, dim=1)
        conf, pred = torch.max(probs, 1)
    return classes[pred.item()], conf.item()

def draw_skeleton(frame, landmarks):
    h, w = frame.shape[:2]
    connections = [
        (11,12),(11,13),(13,15),(12,14),(14,16),
        (11,23),(12,24),(23,24),(23,25),(24,26),(25,27),(26,28)
    ]
    for s, e in connections:
        x1,y1 = int(landmarks[s].x*w), int(landmarks[s].y*h)
        x2,y2 = int(landmarks[e].x*w), int(landmarks[e].y*h)
        cv2.line(frame, (x1,y1), (x2,y2), (0,212,255), 2)
    for lm in landmarks:
        cx, cy = int(lm.x*w), int(lm.y*h)
        cv2.circle(frame, (cx,cy), 5, (255,255,255), -1)
        cv2.circle(frame, (cx,cy), 3, (0,212,255), -1)

# ── Real camera loop ──────────────────────────────────────────────────────────
def real_camera_loop(app, root):
    cap = cv2.VideoCapture(0)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)

    with mp.tasks.vision.PoseLandmarker.create_from_options(options) as landmarker:
        while app._running:
            ret, frame = cap.read()
            if not ret:
                continue

            frame = cv2.flip(frame, 1)
            rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            mp_img = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
            results = landmarker.detect(mp_img)

            if results.pose_landmarks:
                landmarks = results.pose_landmarks[0]
                draw_skeleton(frame, landmarks)

                kp = []
                for l in landmarks:
                    kp.extend([l.x, l.y, l.z, l.visibility])

                exercise, confidence = classify(kp)
                is_correct, feedback, angles = analyze_pose(exercise, landmarks)

                # Rep counting
                elbow_angle = angles.get('elbow_angle', 90)
                reps = rep_counter.update(elbow_angle)

                # Voice
                if feedback:
                    speak(feedback[0])

                # Build angle data
                angle_data = [
                    (k.replace('_', ' ').title(), int(v), min(v/180.0, 1.0))
                    for k, v in angles.items()
                ]
                while len(angle_data) < 3:
                    angle_data.append(("--", 0, 0.0))

                ex_name = exercise.replace('_', ' ').title()
                fb_text = feedback[0] if feedback else ""

                root.after(0, lambda e=ex_name, c=confidence, f=is_correct,
                                      fb=fb_text, a=angle_data[:3], r=reps:
                    app.update_stats(exercise=e, confidence=c, form_good=f,
                                     feedback=fb, angles=a, reps=r))

            # Send frame to canvas
            canvas_w = app.canvas.winfo_width() or 860
            canvas_h = app.canvas.winfo_height() or 698
            frame_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            scale = min(canvas_w / frame_rgb.shape[1], canvas_h / frame_rgb.shape[0])
            nw = int(frame_rgb.shape[1] * scale)
            nh = int(frame_rgb.shape[0] * scale)
            resized = cv2.resize(frame_rgb, (nw, nh))
            img = Image.fromarray(resized)
            imgtk = ImageTk.PhotoImage(image=img)

            def update_canvas(imgtk=imgtk, nw=nw, nh=nh, cw=canvas_w, ch=canvas_h):
                app.canvas.delete("frame")
                app.canvas.create_image(
                    (cw - nw) // 2, (ch - nh) // 2,
                    anchor="nw", image=imgtk, tags="frame"
                )
                app.canvas.tag_lower("frame")
                app.canvas._tk_frame = imgtk

            root.after(0, update_canvas)
            time.sleep(1/30)

    cap.release()

# ── Entry point ───────────────────────────────────────────────────────────────
if __name__ == "__main__":
    root = tk.Tk()
    try:
        root.tk.call("::tk::unsupported::MacWindowStyle",
                     "style", root._w, "document", "closeBox")
    except Exception:
        pass

    app = PoiseApp(root)

    # Disable sim loop, start real camera
    app._sim_running = False
    time.sleep(0.1)

    threading.Thread(
        target=real_camera_loop,
        args=(app, root),
        daemon=True
    ).start()

    root.protocol("WM_DELETE_WINDOW",
                  lambda: (setattr(app, '_running', False), root.destroy()))
    root.mainloop()