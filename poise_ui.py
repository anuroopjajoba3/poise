"""
POISE — AI Fitness Coach
Premium Tkinter UI for real-time pose detection and form feedback.
Window: 1200x750 | Dark theme | macOS compatible
"""

import tkinter as tk
from tkinter import font as tkfont
import threading
import time
import math
import random


BG          = "#07080f"
BG_CARD     = "#0d0f1a"
BG_CARD2    = "#111422"
BORDER      = "#16192b"
CYAN        = "#00d4ff"
CYAN_DIM    = "#0a2030"
GREEN       = "#00ff87"
GREEN_DIM   = "#061a0f"
RED         = "#ff3c5f"
RED_DIM     = "#1a060a"
TEXT_PRI    = "#e8eaf2"
TEXT_SEC    = "#7a7e99"
TEXT_MUTED  = "#3a3e55"

FONT_DISPLAY = "SF Pro Display"
FONT_MONO    = "SF Mono"
FONT_FALLBACK_DISPLAY = "Helvetica Neue"
FONT_FALLBACK_MONO    = "Menlo"


def get_font(family, size, weight="normal"):
    try:
        f = tkfont.Font(family=family, size=size, weight=weight)
        return f
    except Exception:
        fb = FONT_FALLBACK_DISPLAY if "SF Pro" in family else FONT_FALLBACK_MONO
        return tkfont.Font(family=fb, size=size, weight=weight)


class PoiseApp:
    def __init__(self, root: tk.Tk):
        self.root = root
        self.root.title("POISE — AI Fitness Coach")
        self.root.geometry("1200x750")
        self.root.resizable(False, False)
        self.root.configure(bg=BG)

        self.exercise_name  = tk.StringVar(value="Stand in frame...")
        self.confidence     = tk.StringVar(value="0%")
        self.confidence_pct = tk.DoubleVar(value=0.0)
        self.form_good      = tk.BooleanVar(value=True)
        self.form_label     = tk.StringVar(value="--")
        self.feedback_text  = tk.StringVar(value="Move into frame to begin")
        self.rep_count      = tk.StringVar(value="0")
        self.session_time   = tk.StringVar(value="0:00")
        self.calories       = tk.StringVar(value="0 kcal")

        self.angle_vars = [
            (tk.StringVar(value="Elbow Angle"),    tk.StringVar(value=" 0°"), tk.DoubleVar(value=0.0)),
            (tk.StringVar(value="Shoulder Angle"), tk.StringVar(value=" 0°"), tk.DoubleVar(value=0.0)),
            (tk.StringVar(value="Hip Angle"),      tk.StringVar(value=" 0°"), tk.DoubleVar(value=0.0)),
        ]

        self._running = True
        self._sim_running = True  # Set to False when real camera takes over

        self._build_header()
        self._build_main()

        threading.Thread(target=self._session_timer_loop, daemon=True).start()
        threading.Thread(target=self._sim_loop, daemon=True).start()

    def _build_header(self):
        hdr = tk.Frame(self.root, bg=BG_CARD, height=52)
        hdr.pack(fill="x", side="top")
        hdr.pack_propagate(False)

        tk.Frame(self.root, bg=BORDER, height=1).pack(fill="x", side="top")

        logo_frame = tk.Frame(hdr, bg=BG_CARD)
        logo_frame.pack(side="left", padx=20)
        self._build_logo_badge(logo_frame)
        tk.Label(logo_frame, text="POISE", bg=BG_CARD, fg=TEXT_PRI,
                 font=get_font(FONT_DISPLAY, 15, "bold")).pack(side="left", padx=(8, 4))
        tk.Label(logo_frame, text="AI COACH", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 9)).pack(side="left", pady=(4, 0))

        status_frame = tk.Frame(hdr, bg=BG_CARD)
        status_frame.pack(side="left", expand=True)
        for label in ["Camera", "Model", "Voice"]:
            dot_frame = tk.Frame(status_frame, bg=BG_CARD)
            dot_frame.pack(side="left", padx=18)
            dot = tk.Canvas(dot_frame, width=8, height=8, bg=BG_CARD, highlightthickness=0)
            dot.pack(side="left")
            dot.create_oval(1, 1, 7, 7, fill=GREEN, outline="")
            tk.Label(dot_frame, text=label, bg=BG_CARD, fg=TEXT_SEC,
                     font=get_font(FONT_DISPLAY, 10)).pack(side="left", padx=(5, 0))

        right = tk.Frame(hdr, bg=BG_CARD)
        right.pack(side="right", padx=20)
        tk.Label(right, text="v1.0.0", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 10)).pack(side="left", padx=(0, 14))
        self._btn(right, "Settings", command=None).pack(side="left")

    def _build_logo_badge(self, parent):
        c = tk.Canvas(parent, width=28, height=28, bg=BG_CARD, highlightthickness=0)
        c.pack(side="left")
        c.create_rectangle(0, 0, 28, 28, fill="#0a1a22", outline=CYAN, width=1)
        c.create_oval(9, 3, 19, 13, outline=CYAN, width=1.5)
        c.create_line(14, 13, 14, 21, fill=CYAN, width=1.5)
        c.create_line(9, 17, 19, 17, fill=CYAN, width=1.5)
        c.create_line(14, 21, 10, 27, fill=CYAN, width=1.5)
        c.create_line(14, 21, 18, 27, fill=CYAN, width=1.5)

    def _build_main(self):
        main = tk.Frame(self.root, bg=BG)
        main.pack(fill="both", expand=True)
        self._build_camera_panel(main)
        tk.Frame(main, bg=BORDER, width=1).pack(side="left", fill="y")
        self._build_stats_panel(main)

    def _build_camera_panel(self, parent):
        feed_frame = tk.Frame(parent, bg="#04050c")
        feed_frame.pack(side="left", fill="both", expand=True)

        self.canvas = tk.Canvas(feed_frame, bg="#04050c",
                                highlightthickness=0, cursor="none")
        self.canvas.pack(fill="both", expand=True)

        live_frame = tk.Frame(feed_frame, bg="#0a0b14",
                              highlightthickness=1, highlightbackground="#16263a")
        live_frame.place(x=16, y=16)
        self._live_dot = tk.Canvas(live_frame, width=8, height=8,
                                   bg="#0a0b14", highlightthickness=0)
        self._live_dot.pack(side="left", padx=(8, 0), pady=8)
        self._live_dot.create_oval(1, 1, 7, 7, fill=CYAN, outline="", tags="dot")
        tk.Label(live_frame, text="LIVE", bg="#0a0b14", fg=CYAN,
                 font=get_font(FONT_MONO, 9, "bold")).pack(side="left", padx=(4, 0))
        tk.Frame(live_frame, bg="#16263a", width=1).pack(side="left", padx=8, fill="y")
        tk.Label(live_frame, text="30 fps", bg="#0a0b14", fg=TEXT_SEC,
                 font=get_font(FONT_MONO, 9)).pack(side="left", padx=(0, 10), pady=8)

        self._form_badge_frame = tk.Frame(feed_frame, highlightthickness=1)
        self._form_badge_frame.place(x=16, y=16)
        self._form_badge_icon = tk.Label(self._form_badge_frame,
                                         font=get_font(FONT_DISPLAY, 13, "bold"))
        self._form_badge_icon.pack(side="left", padx=(10, 0), pady=7)
        self._form_badge_label = tk.Label(self._form_badge_frame,
                                          font=get_font(FONT_MONO, 9, "bold"))
        self._form_badge_label.pack(side="left", padx=(5, 12), pady=7)

        self.canvas.bind("<Configure>", self._on_canvas_resize)
        self._update_form_badge()

    def _on_canvas_resize(self, event):
        w, h = event.width, event.height
        self._form_badge_frame.place(
            x=w - self._form_badge_frame.winfo_reqwidth() - 16, y=16)
        self._draw_corner_brackets(w, h)

    def _draw_corner_brackets(self, w, h):
        self.canvas.delete("bracket")
        sz, t, color = 18, 2, "#1a3a4a"
        for x1, y1, x2, y2 in [
            (0,0,sz,0),(0,0,0,sz),(w-sz,0,w,0),(w,0,w,sz),
            (0,h-sz,0,h),(0,h,sz,h),(w-sz,h,w,h),(w,h-sz,w,h),
        ]:
            self.canvas.create_line(x1,y1,x2,y2,fill=color,width=t,tags="bracket")

    def _update_form_badge(self):
        good = self.form_good.get()
        if good:
            self._form_badge_frame.configure(bg="#061a0f", highlightbackground="#1a5535")
            self._form_badge_icon.configure(text="✓", bg="#061a0f", fg=GREEN)
            self._form_badge_label.configure(text="GOOD FORM", bg="#061a0f", fg=GREEN)
        else:
            self._form_badge_frame.configure(bg="#1a060a", highlightbackground="#5a1525")
            self._form_badge_icon.configure(text="✗", bg="#1a060a", fg=RED)
            self._form_badge_label.configure(text="FIX FORM", bg="#1a060a", fg=RED)

    def _build_stats_panel(self, parent):
        panel = tk.Frame(parent, bg=BG_CARD, width=340)
        panel.pack(side="left", fill="y")
        panel.pack_propagate(False)

        section1 = tk.Frame(panel, bg=BG_CARD)
        section1.pack(fill="x", padx=20, pady=(18, 0))
        row1 = tk.Frame(section1, bg=BG_CARD)
        row1.pack(fill="x")
        left1 = tk.Frame(row1, bg=BG_CARD)
        left1.pack(side="left")
        tk.Label(left1, text="DETECTED EXERCISE", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(anchor="w")
        tk.Label(left1, textvariable=self.exercise_name, bg=BG_CARD, fg=TEXT_PRI,
                 font=get_font(FONT_DISPLAY, 20, "bold")).pack(anchor="w")
        right1 = tk.Frame(row1, bg=BG_CARD)
        right1.pack(side="right", anchor="ne")
        tk.Label(right1, text="SESSION", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(anchor="e")
        tk.Label(right1, textvariable=self.session_time, bg=BG_CARD, fg=TEXT_SEC,
                 font=get_font(FONT_MONO, 14)).pack(anchor="e")

        conf_row = tk.Frame(section1, bg=BG_CARD)
        conf_row.pack(fill="x", pady=(12, 0))
        tk.Label(conf_row, text="MODEL CONFIDENCE", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(side="left")
        tk.Label(conf_row, textvariable=self.confidence, bg=BG_CARD, fg=CYAN,
                 font=get_font(FONT_MONO, 10)).pack(side="right")
        bar_bg = tk.Frame(section1, bg="#16192b", height=4)
        bar_bg.pack(fill="x", pady=(5, 0))
        bar_bg.pack_propagate(False)
        self._conf_bar = tk.Frame(bar_bg, bg=CYAN, height=4)
        self._conf_bar.place(x=0, y=0, relheight=1, relwidth=0.0)

        self._divider(panel)

        self._form_card = tk.Frame(panel, highlightthickness=1)
        self._form_card.pack(fill="x", padx=20, pady=(12, 0))
        form_inner = tk.Frame(self._form_card)
        form_inner.pack(fill="x", padx=14, pady=12)
        self._form_icon_canvas = tk.Canvas(form_inner, width=34, height=34,
                                           highlightthickness=1)
        self._form_icon_canvas.pack(side="left")
        self._form_icon_oval = self._form_icon_canvas.create_oval(
            2, 2, 32, 32, fill=GREEN_DIM, outline=GREEN, width=1)
        self._form_icon_text = self._form_icon_canvas.create_text(
            17, 17, text="✓", fill=GREEN, font=get_font(FONT_DISPLAY, 13, "bold"))
        text_frame = tk.Frame(form_inner)
        text_frame.pack(side="left", padx=(12, 0))
        self._form_status_label = tk.Label(text_frame, textvariable=self.form_label,
                                           font=get_font(FONT_DISPLAY, 12, "bold"))
        self._form_status_label.pack(anchor="w")
        self._feedback_label = tk.Label(text_frame, textvariable=self.feedback_text,
                                        fg=TEXT_SEC, wraplength=200, justify="left",
                                        font=get_font(FONT_DISPLAY, 10))
        self._feedback_label.pack(anchor="w", pady=(2, 0))
        self._update_form_card()

        counter_frame = tk.Frame(panel, bg=BG_CARD)
        counter_frame.pack(fill="x", padx=20, pady=(12, 0))
        self._set_var    = tk.StringVar(value="1")
        self._streak_var = tk.StringVar(value="0d")
        for label, var, color in [
            ("REPS",   self.rep_count,  CYAN),
            ("SET",    self._set_var,   TEXT_SEC),
            ("STREAK", self._streak_var, TEXT_SEC),
        ]:
            cell = tk.Frame(counter_frame, bg=BG_CARD2,
                            highlightthickness=1, highlightbackground=BORDER)
            cell.pack(side="left", expand=True, fill="x",
                      padx=(0, 6) if label != "STREAK" else 0)
            tk.Label(cell, text=label, bg=BG_CARD2, fg=TEXT_MUTED,
                     font=get_font(FONT_MONO, 8)).pack(pady=(8, 0))
            tk.Label(cell, textvariable=var, bg=BG_CARD2, fg=color,
                     font=get_font(FONT_MONO, 26, "bold")).pack(pady=(0, 8))

        angles_header = tk.Frame(panel, bg=BG_CARD)
        angles_header.pack(fill="x", padx=20, pady=(14, 8))
        tk.Label(angles_header, text="JOINT ANGLES", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(side="left")

        self._angle_bars = []
        for lbl_var, val_var, pct_var in self.angle_vars:
            row = tk.Frame(panel, bg=BG_CARD2,
                           highlightthickness=1, highlightbackground=BORDER)
            row.pack(fill="x", padx=20, pady=2)
            top = tk.Frame(row, bg=BG_CARD2)
            top.pack(fill="x", padx=12, pady=(8, 4))
            tk.Label(top, textvariable=lbl_var, bg=BG_CARD2, fg=TEXT_SEC,
                     font=get_font(FONT_DISPLAY, 10)).pack(side="left")
            tk.Label(top, textvariable=val_var, bg=BG_CARD2, fg=CYAN,
                     font=get_font(FONT_MONO, 11, "bold")).pack(side="right")
            bar_bg2 = tk.Frame(row, bg=BORDER, height=3)
            bar_bg2.pack(fill="x", padx=12, pady=(0, 8))
            bar_bg2.pack_propagate(False)
            bar_fill = tk.Frame(bar_bg2, bg=CYAN, height=3)
            bar_fill.place(x=0, y=0, relheight=1, relwidth=0.0)
            self._angle_bars.append((bar_fill, pct_var))

        voice_card = tk.Frame(panel, bg=BG_CARD2,
                              highlightthickness=1, highlightbackground=BORDER)
        voice_card.pack(fill="x", padx=20, pady=(12, 0))
        mic_canvas = tk.Canvas(voice_card, width=30, height=30,
                               bg=BG_CARD2, highlightthickness=0)
        mic_canvas.pack(side="left", padx=(12, 0), pady=10)
        mic_canvas.create_oval(8, 2, 22, 16, fill="#0a2030", outline=CYAN, width=1)
        mic_canvas.create_line(15, 16, 15, 24, fill=CYAN, width=1)
        mic_canvas.create_arc(8, 12, 22, 26, start=0, extent=-180,
                              outline=CYAN, style="arc", width=1)
        voice_text = tk.Frame(voice_card, bg=BG_CARD2)
        voice_text.pack(side="left", padx=10, pady=10, fill="x", expand=True)
        tk.Label(voice_text, text="VOICE COACH", bg=BG_CARD2, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(anchor="w")
        tk.Label(voice_text, textvariable=self.feedback_text, bg=BG_CARD2,
                 fg=TEXT_SEC, wraplength=180, justify="left",
                 font=get_font(FONT_DISPLAY, 10)).pack(anchor="w")

        tk.Frame(panel, bg=BG_CARD).pack(fill="both", expand=True)
        self._divider(panel)
        bottom = tk.Frame(panel, bg=BG_CARD)
        bottom.pack(fill="x", padx=20, pady=10)
        col = tk.Frame(bottom, bg=BG_CARD)
        col.pack(side="left")
        tk.Label(col, text="CALORIES", bg=BG_CARD, fg=TEXT_MUTED,
                 font=get_font(FONT_MONO, 8)).pack(anchor="w")
        tk.Label(col, textvariable=self.calories, bg=BG_CARD, fg=TEXT_SEC,
                 font=get_font(FONT_MONO, 11)).pack(anchor="w")
        tk.Button(bottom, text="End Session",
                  bg="#1a060a", fg=RED,
                  activebackground="#2a0a12", activeforeground=RED,
                  font=get_font(FONT_DISPLAY, 10, "bold"),
                  relief="flat", bd=0, padx=14, pady=5,
                  highlightthickness=1, highlightbackground="#5a1525",
                  cursor="hand2", command=self._end_session).pack(side="right")

    def _divider(self, parent):
        tk.Frame(parent, bg=BORDER, height=1).pack(fill="x", pady=(12, 0))

    def _btn(self, parent, text, command):
        return tk.Button(parent, text=text, command=command,
                         bg=BG_CARD2, fg=TEXT_SEC,
                         activebackground=BORDER, activeforeground=TEXT_PRI,
                         font=get_font(FONT_DISPLAY, 10),
                         relief="flat", bd=0, padx=12, pady=5,
                         highlightthickness=1, highlightbackground=BORDER,
                         cursor="hand2")

    def _update_form_card(self):
        good = self.form_good.get()
        bg = GREEN_DIM if good else RED_DIM
        border = "#1a5535" if good else "#5a1525"
        icon = "✓" if good else "✗"
        color = GREEN if good else RED
        self._form_card.configure(bg=bg, highlightbackground=border)
        self._form_icon_canvas.configure(bg=bg, highlightbackground=color)
        self._form_icon_canvas.itemconfig(self._form_icon_oval, fill=bg, outline=color)
        self._form_icon_canvas.itemconfig(self._form_icon_text, text=icon, fill=color)
        self._form_status_label.configure(bg=bg, fg=color)
        self._feedback_label.configure(bg=bg)
        for child in self._form_card.winfo_children():
            self._recolor_recursive(child, bg)

    def _recolor_recursive(self, widget, bg):
        try:
            widget.configure(bg=bg)
        except Exception:
            pass
        for child in widget.winfo_children():
            self._recolor_recursive(child, bg)

    def update_stats(self, *, exercise=None, confidence=None,
                     form_good=None, feedback=None, angles=None, reps=None):
        if exercise   is not None: self.exercise_name.set(exercise)
        if confidence is not None:
            self.confidence.set(f"{int(confidence * 100)}%")
            self._conf_bar.place_configure(relwidth=min(confidence, 1.0))
        if form_good is not None and form_good != self.form_good.get():
            self.form_good.set(form_good)
            self.form_label.set("✓  Good Form" if form_good else "✗  Fix Your Form")
            self._update_form_badge()
            self._update_form_card()
        if feedback is not None: self.feedback_text.set(feedback)
        if angles is not None:
            for i, (lbl, val, pct) in enumerate(angles):
                if i < len(self.angle_vars):
                    l_var, v_var, p_var = self.angle_vars[i]
                    l_var.set(lbl)
                    v_var.set(f"{int(val):>3}°")
                    bar_fill, _ = self._angle_bars[i]
                    bar_fill.place_configure(relwidth=min(float(pct), 1.0))
        if reps is not None: self.rep_count.set(str(reps))

    def _session_timer_loop(self):
        start = time.time()
        while self._running:
            elapsed = int(time.time() - start)
            mins, secs = divmod(elapsed, 60)
            self.root.after(0, self.session_time.set, f"{mins}:{secs:02d}")
            time.sleep(1)

    def _sim_loop(self):
        """Disabled when real camera is running."""
        time.sleep(0.5)
        while self._running and self._sim_running:
            time.sleep(1/30)

    def _end_session(self):
        self._running = False
        self.root.quit()


def main():
    root = tk.Tk()
    try:
        root.tk.call("::tk::unsupported::MacWindowStyle",
                     "style", root._w, "document", "closeBox")
    except Exception:
        pass
    app = PoiseApp(root)
    root.protocol("WM_DELETE_WINDOW",
                  lambda: (setattr(app, '_running', False), root.destroy()))
    root.mainloop()


if __name__ == "__main__":
    main()