import tkinter as tk
from tkinter import ttk
from PIL import Image, ImageTk
import mediapipe as mp
import cv2
import torch
import torch.nn as nn
import numpy as np
import threading
import time
import sys
import pyttsx3

sys.path.insert(0, 'backend/ml/inference')
from angle_calculator import analyze_pose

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

checkpoint = torch.load("backend/ml/models/best_model.pt", weights_only=False)
classes = checkpoint['label_encoder_classes']
classifier = PoseClassifier(132, len(classes))
classifier.load_state_dict(checkpoint['model_state_dict'])
classifier.eval()

engine = pyttsx3.init()
engine.setProperty('rate', 145)
last_speak_time = 0
last_msg = ""

def speak(text):
    global last_speak_time, last_msg
    now = time.time()
    if now - last_speak_time > 4 and text != last_msg:
        threading.Thread(
            target=lambda: (engine.say(text), engine.runAndWait()),
            daemon=True
        ).start()
        last_speak_time = now
        last_msg = text

model_path = "pose_landmarker.task"
BaseOptions = mp.tasks.BaseOptions
PoseLandmarker = mp.tasks.vision.PoseLandmarker
PoseLandmarkerOptions = mp.tasks.vision.PoseLandmarkerOptions
VisionRunningMode = mp.tasks.vision.RunningMode

options = PoseLandmarkerOptions(
    base_options=BaseOptions(model_asset_path=model_path),
    running_mode=VisionRunningMode.IMAGE
)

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
        cv2.line(frame, (x1,y1), (x2,y2), (64,224,208), 3)
    for lm in landmarks:
        cx, cy = int(lm.x*w), int(lm.y*h)
        cv2.circle(frame, (cx,cy), 6, (255,255,255), -1)
        cv2.circle(frame, (cx,cy), 4, (64,224,208), -1)

# ── UI ──────────────────────────────────────────────
BG      = "#0d0d0d"
CARD    = "#161616"
ACCENT  = "#00e5ff"
GREEN   = "#00e676"
RED     = "#ff1744"
GOLD    = "#ffd600"
WHITE   = "#ffffff"
GRAY    = "#888888"

root = tk.Tk()
root.title("Poise")
root.configure(bg=BG)
root.geometry("1100x720")
root.resizable(False, False)

# ── LEFT PANEL (video) ──
left = tk.Frame(root, bg=BG, width=720)
left.pack(side="left", fill="both", padx=(20,10), pady=20)
left.pack_propagate(False)

# Logo
logo_frame = tk.Frame(left, bg=BG)
logo_frame.pack(fill="x", pady=(0,10))
tk.Label(logo_frame, text="POISE", font=("Helvetica Neue", 22, "bold"),
         fg=ACCENT, bg=BG).pack(side="left")
tk.Label(logo_frame, text="  AI FITNESS COACH",
         font=("Helvetica Neue", 10), fg=GRAY, bg=BG).pack(side="left", pady=4)

# Video
video_label = tk.Label(left, bg="#111111",
                       relief="flat", bd=0)
video_label.pack(fill="both", expand=True)

# ── RIGHT PANEL (stats) ──
right = tk.Frame(root, bg=BG, width=360)
right.pack(side="right", fill="both", padx=(10,20), pady=20)
right.pack_propagate(False)

def card(parent, pady=8):
    f = tk.Frame(parent, bg=CARD, padx=16, pady=12)
    f.pack(fill="x", pady=pady)
    return f

# Exercise card
ex_card = card(right)
tk.Label(ex_card, text="DETECTED EXERCISE",
         font=("Helvetica Neue", 9), fg=GRAY, bg=CARD).pack(anchor="w")
exercise_var = tk.StringVar(value="Stand in frame...")
exercise_lbl = tk.Label(ex_card, textvariable=exercise_var,
                        font=("Helvetica Neue", 20, "bold"),
                        fg=ACCENT, bg=CARD)
exercise_lbl.pack(anchor="w", pady=(4,0))

conf_var = tk.StringVar(value="")
tk.Label(ex_card, textvariable=conf_var,
         font=("Helvetica Neue", 11), fg=GRAY, bg=CARD).pack(anchor="w")

# Form card
form_card = card(right)
tk.Label(form_card, text="FORM STATUS",
         font=("Helvetica Neue", 9), fg=GRAY, bg=CARD).pack(anchor="w")
form_var = tk.StringVar(value="--")
form_lbl = tk.Label(form_card, textvariable=form_var,
                    font=("Helvetica Neue", 18, "bold"),
                    fg=WHITE, bg=CARD)
form_lbl.pack(anchor="w", pady=(4,0))

# Feedback card
fb_card = card(right)
tk.Label(fb_card, text="COACHING FEEDBACK",
         font=("Helvetica Neue", 9), fg=GRAY, bg=CARD).pack(anchor="w")
fb_var = tk.StringVar(value="Get into position to begin")
tk.Label(fb_card, textvariable=fb_var,
         font=("Helvetica Neue", 13),
         fg=GOLD, bg=CARD,
         wraplength=300, justify="left").pack(anchor="w", pady=(4,0))

# Angles card
angles_card = card(right)
tk.Label(angles_card, text="JOINT ANGLES",
         font=("Helvetica Neue", 9), fg=GRAY, bg=CARD).pack(anchor="w")
angles_var = tk.StringVar(value="")
tk.Label(angles_card, textvariable=angles_var,
         font=("Helvetica Neue", 12),
         fg=WHITE, bg=CARD, justify="left").pack(anchor="w", pady=(4,0))

# Tip card
tip_card = card(right, pady=16)
tk.Label(tip_card, text="💡  Move back so your full body is visible",
         font=("Helvetica Neue", 10), fg=GRAY, bg=CARD,
         wraplength=300, justify="left").pack(anchor="w")

# ── CAMERA LOOP ──
cap = cv2.VideoCapture(0)
cap.set(cv2.CAP_PROP_FRAME_WIDTH, 1280)
cap.set(cv2.CAP_PROP_FRAME_HEIGHT, 720)

def update():
    with PoseLandmarker.create_from_options(options) as lm_model:
        while True:
            ret, frame = cap.read()
            if not ret:
                break

            frame = cv2.flip(frame, 1)
            rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            mp_img = mp.Image(image_format=mp.ImageFormat.SRGB, data=rgb)
            results = lm_model.detect(mp_img)

            if results.pose_landmarks:
                landmarks = results.pose_landmarks[0]
                draw_skeleton(frame, landmarks)

                kp = []
                for l in landmarks:
                    kp.extend([l.x, l.y, l.z, l.visibility])

                exercise, confidence = classify(kp)
                is_correct, feedback, angles = analyze_pose(exercise, landmarks)

                if feedback:
                    speak(feedback[0])

                color = GREEN if is_correct else RED
                ex_name = exercise.replace("_", " ").title()
                angle_str = "\n".join(
                    f"{k.replace('_',' ').title()}: {v}°"
                    for k,v in angles.items()
                )

                root.after(0, exercise_var.set, ex_name)
                root.after(0, conf_var.set, f"Confidence: {confidence:.0%}")
                root.after(0, form_var.set,
                           "✓  Good Form" if is_correct else "✗  Fix Your Form")
                root.after(0, form_lbl.config, {"fg": color})
                root.after(0, fb_var.set,
                           feedback[0] if feedback else "")
                root.after(0, angles_var.set, angle_str)
            else:
                root.after(0, exercise_var.set, "No pose detected")
                root.after(0, form_var.set, "--")
                root.after(0, fb_var.set, "Move into frame")

            # Resize for panel
            h, w = frame.shape[:2]
            target_w, target_h = 680, 520
            scale = min(target_w/w, target_h/h)
            nw, nh = int(w*scale), int(h*scale)
            resized = cv2.resize(
                cv2.cvtColor(frame, cv2.COLOR_BGR2RGB),
                (nw, nh)
            )
            img = ImageTk.PhotoImage(Image.fromarray(resized))
            root.after(0, video_label.config, {"image": img})
            root.after(0, setattr, video_label, "imgtk", img)

threading.Thread(target=update, daemon=True).start()
print("🏋️  Poise started!")
root.mainloop()
cap.release()
