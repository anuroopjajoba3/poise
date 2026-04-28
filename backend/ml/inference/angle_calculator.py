import numpy as np

def calculate_angle(a, b, c):
    """
    Calculate angle at point b given three points a, b, c.
    Returns angle in degrees.
    """
    a = np.array(a)
    b = np.array(b)
    c = np.array(c)

    radians = np.arctan2(c[1]-b[1], c[0]-b[0]) - \
              np.arctan2(a[1]-b[1], a[0]-b[0])
    angle = np.abs(radians * 180.0 / np.pi)

    if angle > 180.0:
        angle = 360 - angle

    return angle

# MediaPipe landmark indices
LANDMARKS = {
    'nose': 0,
    'left_shoulder': 11, 'right_shoulder': 12,
    'left_elbow': 13,    'right_elbow': 14,
    'left_wrist': 15,    'right_wrist': 16,
    'left_hip': 23,      'right_hip': 24,
    'left_knee': 25,     'right_knee': 26,
    'left_ankle': 27,    'right_ankle': 28,
}

def get_point(landmarks, name):
    """Get (x, y) for a landmark by name."""
    idx = LANDMARKS[name]
    lm = landmarks[idx]
    return [lm.x, lm.y]

def analyze_pushup(landmarks):
    """
    Analyze pushup form and return feedback.
    Returns: (is_correct, feedback_message, angles)
    """
    feedback = []
    is_correct = True

    # Elbow angle — should be ~90 degrees at bottom
    left_elbow_angle = calculate_angle(
        get_point(landmarks, 'left_shoulder'),
        get_point(landmarks, 'left_elbow'),
        get_point(landmarks, 'left_wrist')
    )
    right_elbow_angle = calculate_angle(
        get_point(landmarks, 'right_shoulder'),
        get_point(landmarks, 'right_elbow'),
        get_point(landmarks, 'right_wrist')
    )
    elbow_angle = (left_elbow_angle + right_elbow_angle) / 2

    # Hip angle — should be ~180 degrees (straight body)
    left_hip_angle = calculate_angle(
        get_point(landmarks, 'left_shoulder'),
        get_point(landmarks, 'left_hip'),
        get_point(landmarks, 'left_knee')
    )

    # Check elbow angle
    if elbow_angle > 160:
        feedback.append("Lower your chest more")
        is_correct = False
    elif elbow_angle < 70:
        feedback.append("Push up more")
        is_correct = False

    # Check body alignment
    if left_hip_angle < 160:
        feedback.append("Keep your body straight, don't bend at the hips")
        is_correct = False
    elif left_hip_angle > 200:
        feedback.append("Lower your hips, don't sag")
        is_correct = False

    if is_correct:
        feedback.append("Great form! Keep it up!")

    return is_correct, feedback, {
        'elbow_angle': round(elbow_angle, 1),
        'hip_angle': round(left_hip_angle, 1)
    }

def analyze_bicep_curl(landmarks):
    """Analyze bicep curl form."""
    feedback = []
    is_correct = True

    left_elbow_angle = calculate_angle(
        get_point(landmarks, 'left_shoulder'),
        get_point(landmarks, 'left_elbow'),
        get_point(landmarks, 'left_wrist')
    )
    right_elbow_angle = calculate_angle(
        get_point(landmarks, 'right_shoulder'),
        get_point(landmarks, 'right_elbow'),
        get_point(landmarks, 'right_wrist')
    )
    elbow_angle = (left_elbow_angle + right_elbow_angle) / 2

    if elbow_angle > 160:
        feedback.append("Curl your arms up more")
        is_correct = False
    elif elbow_angle < 30:
        feedback.append("Lower the weight back down")
        is_correct = False

    # Check if elbows are moving (bad form)
    shoulder_elbow_angle = calculate_angle(
        get_point(landmarks, 'left_hip'),
        get_point(landmarks, 'left_shoulder'),
        get_point(landmarks, 'left_elbow')
    )
    if shoulder_elbow_angle > 30:
        feedback.append("Keep your elbows close to your body")
        is_correct = False

    if is_correct:
        feedback.append("Perfect curl form!")

    return is_correct, feedback, {'elbow_angle': round(elbow_angle, 1)}

def analyze_deadlift(landmarks):
    """Analyze deadlift form."""
    feedback = []
    is_correct = True

    # Back angle — should be relatively straight
    back_angle = calculate_angle(
        get_point(landmarks, 'left_shoulder'),
        get_point(landmarks, 'left_hip'),
        get_point(landmarks, 'left_knee')
    )

    # Knee angle
    knee_angle = calculate_angle(
        get_point(landmarks, 'left_hip'),
        get_point(landmarks, 'left_knee'),
        get_point(landmarks, 'left_ankle')
    )

    if back_angle < 120:
        feedback.append("Keep your back straighter")
        is_correct = False

    if knee_angle < 90:
        feedback.append("Don't bend your knees too much")
        is_correct = False

    if is_correct:
        feedback.append("Good deadlift form!")

    return is_correct, feedback, {
        'back_angle': round(back_angle, 1),
        'knee_angle': round(knee_angle, 1)
    }

def analyze_yoga(landmarks):
    """Analyze general yoga pose."""
    feedback = []
    is_correct = True

    # Check balance — are shoulders level?
    left_shoulder = get_point(landmarks, 'left_shoulder')
    right_shoulder = get_point(landmarks, 'right_shoulder')
    shoulder_diff = abs(left_shoulder[1] - right_shoulder[1])

    if shoulder_diff > 0.1:
        feedback.append("Level your shoulders")
        is_correct = False

    # Check hip alignment
    left_hip = get_point(landmarks, 'left_hip')
    right_hip = get_point(landmarks, 'right_hip')
    hip_diff = abs(left_hip[1] - right_hip[1])

    if hip_diff > 0.15:
        feedback.append("Square your hips")
        is_correct = False

    if is_correct:
        feedback.append("Beautiful pose! Hold it steady!")

    return is_correct, feedback, {
        'shoulder_level': round(shoulder_diff, 3),
        'hip_level': round(hip_diff, 3)
    }

# Main analyzer dispatcher
EXERCISE_ANALYZERS = {
    'pushup': analyze_pushup,
    'bicep_curl': analyze_bicep_curl,
    'deadlift': analyze_deadlift,
    'yoga': analyze_yoga,
}

def analyze_pose(exercise, landmarks):
    """
    Main entry point. Given exercise name and landmarks,
    return coaching feedback.
    """
    analyzer = EXERCISE_ANALYZERS.get(exercise)
    if not analyzer:
        return True, ["Exercise not recognized"], {}

    return analyzer(landmarks)

if __name__ == "__main__":
    print("✅ Angle calculator module loaded successfully!")
    print(f"Supported exercises: {list(EXERCISE_ANALYZERS.keys())}")
    a = [0, 0]
    b = [1, 0]
    c = [1, 1]
    angle = calculate_angle(a, b, c)
    print(f"Test angle calculation: {angle}° (expected: 90°)")
