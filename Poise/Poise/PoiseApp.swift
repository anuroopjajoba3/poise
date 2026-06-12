import AVFoundation
import SwiftUI

// MARK: - Color Extension
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3:  (a,r,g,b) = (255,(int>>8)*17,(int>>4 & 0xF)*17,(int & 0xF)*17)
        case 6:  (a,r,g,b) = (255,int>>16,int>>8 & 0xFF,int & 0xFF)
        case 8:  (a,r,g,b) = (int>>24,int>>16 & 0xFF,int>>8 & 0xFF,int & 0xFF)
        default: (a,r,g,b) = (255,255,255,255)
        }
        self.init(.sRGB, red: Double(r)/255, green: Double(g)/255, blue: Double(b)/255, opacity: Double(a)/255)
    }
}

// MARK: - Models
struct Exercise: Identifiable {
    let id = UUID()
    let name: String
    let muscles: String
    let equipment: String
    let sets: Int
    let reps: String
    let icon: String
}

struct ExerciseCategory: Identifiable {
    let id = UUID()
    let name: String
    let emoji: String
    let color: String
    let exercises: [Exercise]
}

// MARK: - Data
let exerciseCategories: [ExerciseCategory] = [
    ExerciseCategory(name: "Chest", emoji: "💪", color: "7c3aed", exercises: [
        Exercise(name: "Push Up",           muscles: "Chest · Triceps · Core",      equipment: "No Equipment", sets: 3, reps: "15", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Wide Push Up",      muscles: "Outer Chest · Shoulders",     equipment: "No Equipment", sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Diamond Push Up",   muscles: "Inner Chest · Triceps",       equipment: "No Equipment", sets: 3, reps: "10", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Incline Push Up",   muscles: "Upper Chest · Shoulders",     equipment: "No Equipment", sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Decline Push Up",   muscles: "Lower Chest · Triceps",       equipment: "No Equipment", sets: 3, reps: "10", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Dumbbell Press",    muscles: "Chest · Anterior Deltoid",    equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Dumbbell Fly",      muscles: "Chest · Shoulders",           equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
    ]),
    ExerciseCategory(name: "Arms", emoji: "💪", color: "0ea5e9", exercises: [
        Exercise(name: "Bicep Curl",         muscles: "Biceps Brachii",             equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Hammer Curl",        muscles: "Biceps · Brachioradialis",   equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Concentration Curl", muscles: "Biceps Peak",                equipment: "Dumbbell",     sets: 3, reps: "10", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Tricep Dip",         muscles: "Triceps · Chest",            equipment: "Chair",        sets: 3, reps: "15", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Tricep Kickback",    muscles: "Triceps",                    equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Overhead Extension", muscles: "Long Head Triceps",          equipment: "Dumbbell",     sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Zottman Curl",       muscles: "Biceps · Forearms",          equipment: "Dumbbells",    sets: 3, reps: "10", icon: "figure.strengthtraining.traditional"),
    ]),
    ExerciseCategory(name: "Back", emoji: "🔙", color: "22c55e", exercises: [
        Exercise(name: "Superman Hold",      muscles: "Lower Back · Glutes",        equipment: "No Equipment", sets: 3, reps: "30s", icon: "figure.core.training"),
        Exercise(name: "Back Extension",     muscles: "Lower Back · Glutes",        equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.core.training"),
        Exercise(name: "Reverse Snow Angel", muscles: "Upper Back · Rear Delts",   equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.arms.open"),
        Exercise(name: "Dumbbell Row",       muscles: "Back · Biceps",              equipment: "Dumbbells",    sets: 3, reps: "12",  icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Dumbbell Deadlift",  muscles: "Lower Back · Hamstrings",   equipment: "Dumbbells",    sets: 3, reps: "10",  icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Good Morning",       muscles: "Lower Back · Hamstrings",   equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.strengthtraining.traditional"),
    ]),
    ExerciseCategory(name: "Shoulders", emoji: "🏋️", color: "f59e0b", exercises: [
        Exercise(name: "Pike Push Up",       muscles: "Shoulders · Triceps",        equipment: "No Equipment", sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Lateral Raise",      muscles: "Medial Deltoid",             equipment: "Dumbbells",    sets: 3, reps: "15", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Front Raise",        muscles: "Anterior Deltoid",           equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Shoulder Press",     muscles: "Shoulders · Triceps",        equipment: "Dumbbells",    sets: 3, reps: "12", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Rear Delt Fly",      muscles: "Rear Delts · Upper Back",   equipment: "Dumbbells",    sets: 3, reps: "15", icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Arnold Press",       muscles: "All Deltoid Heads",          equipment: "Dumbbells",    sets: 3, reps: "10", icon: "figure.strengthtraining.traditional"),
    ]),
    ExerciseCategory(name: "Legs", emoji: "🦵", color: "16a34a", exercises: [
        Exercise(name: "Squat",              muscles: "Quads · Glutes · Core",      equipment: "No Equipment", sets: 4, reps: "20",  icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Jump Squat",         muscles: "Quads · Glutes · Calves",   equipment: "No Equipment", sets: 3, reps: "12",  icon: "figure.run"),
        Exercise(name: "Lunges",             muscles: "Quads · Glutes",             equipment: "No Equipment", sets: 3, reps: "12",  icon: "figure.walk"),
        Exercise(name: "Reverse Lunge",      muscles: "Hamstrings · Glutes",        equipment: "No Equipment", sets: 3, reps: "12",  icon: "figure.walk"),
        Exercise(name: "Glute Bridge",       muscles: "Glutes · Hamstrings",        equipment: "No Equipment", sets: 3, reps: "20",  icon: "figure.core.training"),
        Exercise(name: "Single Leg Glute",   muscles: "Glutes · Core Balance",     equipment: "No Equipment", sets: 3, reps: "12",  icon: "figure.core.training"),
        Exercise(name: "Wall Sit",           muscles: "Quads · Glutes",             equipment: "No Equipment", sets: 3, reps: "45s", icon: "figure.stand"),
        Exercise(name: "Calf Raise",         muscles: "Calves",                     equipment: "No Equipment", sets: 3, reps: "25",  icon: "figure.walk"),
        Exercise(name: "Dumbbell Squat",     muscles: "Quads · Glutes",             equipment: "Dumbbells",    sets: 3, reps: "15",  icon: "figure.strengthtraining.traditional"),
        Exercise(name: "Sumo Squat",         muscles: "Inner Thighs · Glutes",     equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.strengthtraining.traditional"),
    ]),
    ExerciseCategory(name: "Core & Abs", emoji: "🔥", color: "ef4444", exercises: [
        Exercise(name: "Plank",              muscles: "Core · Shoulders",           equipment: "No Equipment", sets: 3, reps: "45s", icon: "figure.core.training"),
        Exercise(name: "Side Plank",         muscles: "Obliques · Core",            equipment: "No Equipment", sets: 3, reps: "30s", icon: "figure.core.training"),
        Exercise(name: "Crunches",           muscles: "Upper Abs",                  equipment: "No Equipment", sets: 3, reps: "20",  icon: "figure.core.training"),
        Exercise(name: "Bicycle Crunch",     muscles: "Abs · Obliques",             equipment: "No Equipment", sets: 3, reps: "20",  icon: "figure.core.training"),
        Exercise(name: "Leg Raise",          muscles: "Lower Abs",                  equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.core.training"),
        Exercise(name: "Mountain Climber",   muscles: "Core · Cardio",              equipment: "No Equipment", sets: 3, reps: "30",  icon: "figure.core.training"),
        Exercise(name: "Russian Twist",      muscles: "Obliques · Core",            equipment: "No Equipment", sets: 3, reps: "20",  icon: "figure.core.training"),
        Exercise(name: "Dead Bug",           muscles: "Core Stability",             equipment: "No Equipment", sets: 3, reps: "10",  icon: "figure.core.training"),
        Exercise(name: "Flutter Kicks",      muscles: "Lower Abs · Hip Flexors",   equipment: "No Equipment", sets: 3, reps: "30",  icon: "figure.core.training"),
        Exercise(name: "V-Up",              muscles: "Full Abs",                   equipment: "No Equipment", sets: 3, reps: "15",  icon: "figure.core.training"),
    ]),
    ExerciseCategory(name: "Cardio", emoji: "❤️", color: "ec4899", exercises: [
        Exercise(name: "Jumping Jacks",      muscles: "Full Body · Cardio",         equipment: "No Equipment", sets: 3, reps: "30",  icon: "figure.run"),
        Exercise(name: "Burpees",            muscles: "Full Body · Cardio",         equipment: "No Equipment", sets: 3, reps: "10",  icon: "figure.run"),
        Exercise(name: "High Knees",         muscles: "Core · Cardio · Legs",      equipment: "No Equipment", sets: 3, reps: "30",  icon: "figure.run"),
        Exercise(name: "Jump Rope",          muscles: "Calves · Cardio",            equipment: "Jump Rope",    sets: 3, reps: "60s", icon: "figure.run"),
        Exercise(name: "Box Step Up",        muscles: "Quads · Glutes · Cardio",   equipment: "Chair/Step",   sets: 3, reps: "15",  icon: "figure.walk"),
        Exercise(name: "Skaters",            muscles: "Legs · Balance · Cardio",   equipment: "No Equipment", sets: 3, reps: "20",  icon: "figure.run"),
    ]),
    ExerciseCategory(name: "Yoga & Stretch", emoji: "🧘", color: "a78bfa", exercises: [
        Exercise(name: "Tadasana",              muscles: "Full Body Alignment",        equipment: "Mat", sets: 1, reps: "60s",  icon: "figure.yoga"),
        Exercise(name: "Vrikshasana",           muscles: "Balance · Core · Legs",     equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Virabhadrasana I",      muscles: "Legs · Hips · Shoulders",   equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Virabhadrasana II",     muscles: "Legs · Core · Arms",        equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Virabhadrasana III",    muscles: "Balance · Core · Back",     equipment: "Mat", sets: 1, reps: "20s",  icon: "figure.yoga"),
        Exercise(name: "Trikonasana",           muscles: "Legs · Hips · Spine",       equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Ardha Chandrasana",     muscles: "Balance · Hips · Core",     equipment: "Mat", sets: 1, reps: "20s",  icon: "figure.yoga"),
        Exercise(name: "Natarajasana",          muscles: "Balance · Back · Legs",     equipment: "Mat", sets: 1, reps: "20s",  icon: "figure.yoga"),
        Exercise(name: "Uttanasana",            muscles: "Hamstrings · Lower Back",   equipment: "Mat", sets: 1, reps: "45s",  icon: "figure.yoga"),
        Exercise(name: "Adho Mukha Svanasana",  muscles: "Hamstrings · Shoulders",   equipment: "Mat", sets: 1, reps: "60s",  icon: "figure.yoga"),
        Exercise(name: "Prasarita",             muscles: "Hamstrings · Inner Thighs", equipment: "Mat", sets: 1, reps: "45s",  icon: "figure.yoga"),
        Exercise(name: "Padmasana",             muscles: "Hips · Knees · Ankles",     equipment: "Mat", sets: 1, reps: "3min", icon: "figure.yoga"),
        Exercise(name: "Sukhasana",             muscles: "Hips · Lower Back",         equipment: "Mat", sets: 1, reps: "3min", icon: "figure.yoga"),
        Exercise(name: "Paschimottanasana",     muscles: "Hamstrings · Spine",        equipment: "Mat", sets: 1, reps: "60s",  icon: "figure.yoga"),
        Exercise(name: "Janu Sirsasana",        muscles: "Hamstrings · Spine",        equipment: "Mat", sets: 1, reps: "45s",  icon: "figure.yoga"),
        Exercise(name: "Ardha Matsyendrasana",  muscles: "Spine · Hips · Shoulders",  equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Bhujangasana",          muscles: "Back · Chest · Core",       equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Ustrasana",             muscles: "Spine · Chest · Hips",      equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Dhanurasana",           muscles: "Back · Chest · Hip Flexors",equipment: "Mat", sets: 1, reps: "30s",  icon: "figure.yoga"),
        Exercise(name: "Setu Bandhasana",       muscles: "Glutes · Back · Chest",     equipment: "Mat", sets: 1, reps: "45s",  icon: "figure.yoga"),
        Exercise(name: "Balasana",              muscles: "Back · Hips · Shoulders",   equipment: "Mat", sets: 1, reps: "60s",  icon: "figure.yoga"),
        Exercise(name: "Supta Baddha",          muscles: "Inner Thighs · Hips",       equipment: "Mat", sets: 1, reps: "2min", icon: "figure.yoga"),
        Exercise(name: "Savasana",              muscles: "Full Body Relaxation",       equipment: "Mat", sets: 1, reps: "5min", icon: "figure.yoga"),
        Exercise(name: "Surya Namaskar",        muscles: "Full Body · Flexibility",   equipment: "Mat", sets: 1, reps: "5",    icon: "figure.yoga"),
        Exercise(name: "Cat-Cow",               muscles: "Spine · Back · Core",       equipment: "Mat", sets: 1, reps: "10",   icon: "figure.yoga"),
    ]),
]

// MARK: - App Entry Point
@main
struct PoiseApp: App {
    var body: some Scene { WindowGroup { AppRoot() } }
}

struct AppRoot: View {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    var body: some View {
        if hasCompletedOnboarding { MainTabView() }
        else { OnboardingView(hasCompletedOnboarding: $hasCompletedOnboarding) }
    }
}

struct MainTabView: View {
    @State private var selectedTab = 0
    var body: some View {
        TabView(selection: $selectedTab) {
            ContentView().tabItem { Label("Home", systemImage: "house.fill") }.tag(0)
            TrainView().tabItem { Label("Train", systemImage: "play.circle.fill") }.tag(1)
            ProgressTabView().tabItem { Label("Progress", systemImage: "chart.bar.fill") }.tag(2)
            ProfileView().tabItem { Label("Profile", systemImage: "person.fill") }.tag(3)
        }
        .accentColor(Color(hex: "7c3aed"))
    }
}

// MARK: - ONBOARDING
struct OnboardingView: View {
    @Binding var hasCompletedOnboarding: Bool
    @State private var step = 0
    @State private var selectedGoal: Int? = nil
    @State private var selectedLevel: Int? = nil
    @State private var selectedEquipment: Int? = nil
    let goals = ["Lose Weight","Build Muscle","Stay Active","Improve Flexibility"]
    let levels = [("Beginner","New to working out or getting back into it"),("Intermediate","Training regularly, know the basics"),("Advanced","5+ workouts per week, strong foundations")]
    let equipment = [("No Equipment","Bodyweight only — no gear needed"),("Dumbbells","I have a pair of dumbbells at home"),("Both","Bodyweight + dumbbells available")]
    var body: some View {
        ZStack {
            if step == 0 { SplashStep(onContinue: { withAnimation { step = 1 } }) }
            if step == 1 { GoalStep(selected: $selectedGoal, goals: goals, onContinue: { withAnimation { step = 2 } }) }
            if step == 2 { LevelStep(selected: $selectedLevel, levels: levels, onContinue: { withAnimation { step = 3 } }) }
            if step == 3 { EquipmentStep(selected: $selectedEquipment, equipment: equipment, onContinue: { hasCompletedOnboarding = true }) }
        }
        .animation(.easeInOut(duration: 0.3), value: step)
    }
}

struct SplashStep: View {
    let onContinue: () -> Void
    var body: some View {
        ZStack {
            Color(hex: "0c0c0e").ignoresSafeArea()
            RadialGradient(colors: [Color(hex: "4a2800").opacity(0.5), .clear], center: .init(x:0.4,y:0.6), startRadius:0, endRadius:320).ignoresSafeArea()
            RadialGradient(colors: [Color(hex: "2d0060").opacity(0.4), .clear], center: .init(x:0.75,y:0.2), startRadius:0, endRadius:280).ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                Image(systemName: "figure.strengthtraining.traditional").font(.system(size: 90)).foregroundColor(.white.opacity(0.07)).padding(.bottom, 44)
                VStack(alignment: .leading, spacing: 10) {
                    Text("POISE").font(.system(size: 72, weight: .black)).foregroundColor(.white).tracking(-3)
                    Text("MASTER YOUR FORM").font(.system(size: 12, weight: .semibold)).foregroundColor(.white.opacity(0.38)).tracking(5)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28)
                Spacer()
                VStack(spacing: 12) {
                    Button(action: onContinue) {
                        Text("Get Started").font(.system(size: 17, weight: .black)).frame(maxWidth: .infinity).padding(.vertical, 18).background(Color.white).foregroundColor(.black).cornerRadius(14)
                    }
                    Button(action: {}) {
                        Text("Sign In").font(.system(size: 17, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 18).overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.2), lineWidth: 1)).foregroundColor(.white.opacity(0.65))
                    }
                }
                .padding(.horizontal, 28).padding(.bottom, 52)
            }
        }
    }
}

struct GoalStep: View {
    @Binding var selected: Int?; let goals: [String]; let onContinue: () -> Void
    var body: some View {
        OnboardingStepLayout(step:0,total:3,title:"What's your\nprimary goal?",subtitle:"We'll personalise your plan.",canContinue:selected != nil,onContinue:onContinue) {
            ForEach(goals.indices,id:\.self) { i in SelectionRow(label:goals[i],isSelected:selected==i){selected=i} }
        }
    }
}
struct LevelStep: View {
    @Binding var selected: Int?; let levels: [(String,String)]; let onContinue: () -> Void
    var body: some View {
        OnboardingStepLayout(step:1,total:3,title:"What's your\nfitness level?",subtitle:"We'll adjust difficulty over time.",canContinue:selected != nil,onContinue:onContinue) {
            ForEach(levels.indices,id:\.self) { i in SelectionRowDetail(title:levels[i].0,detail:levels[i].1,isSelected:selected==i){selected=i} }
        }
    }
}
struct EquipmentStep: View {
    @Binding var selected: Int?; let equipment: [(String,String)]; let onContinue: () -> Void
    var body: some View {
        OnboardingStepLayout(step:2,total:3,title:"What equipment\ndo you have?",subtitle:"All workouts are home-friendly.",canContinue:selected != nil,onContinue:onContinue) {
            ForEach(equipment.indices,id:\.self) { i in SelectionRowDetail(title:equipment[i].0,detail:equipment[i].1,isSelected:selected==i){selected=i} }
        }
    }
}

struct OnboardingStepLayout<Content: View>: View {
    let step:Int; let total:Int; let title:String; let subtitle:String; let canContinue:Bool; let onContinue:()->Void
    @ViewBuilder let content: Content
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            VStack(spacing:0) {
                HStack(spacing:6) {
                    ForEach(0..<total,id:\.self) { i in
                        RoundedRectangle(cornerRadius:2).fill(i<=step ? Color.black : Color(hex:"e4e4e7")).frame(width:i<=step ? 24:14,height:3).animation(.spring(),value:step)
                    }
                    Spacer()
                }
                .padding(.horizontal,24).padding(.top,64)
                VStack(alignment:.leading,spacing:8) {
                    Text(title).font(.system(size:34,weight:.black)).foregroundColor(.black).tracking(-0.5)
                    Text(subtitle).font(.system(size:15)).foregroundColor(Color(hex:"8e8e93"))
                }
                .frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,24).padding(.top,28).padding(.bottom,24)
                ScrollView { VStack(spacing:10){content}.padding(.horizontal,24) }
                Spacer()
                Button(action:{if canContinue{onContinue()}}) {
                    Text("Continue").font(.system(size:17,weight:.black)).frame(maxWidth:.infinity).padding(.vertical,18).background(canContinue ? Color.black : Color(hex:"e4e4e7")).foregroundColor(canContinue ? .white : Color(hex:"a1a1aa")).cornerRadius(14)
                }
                .padding(.horizontal,24).padding(.bottom,52).animation(.easeInOut(duration:0.2),value:canContinue)
            }
        }
    }
}

struct SelectionRow: View {
    let label:String; let isSelected:Bool; let onTap:()->Void
    var body: some View {
        Button(action:onTap) {
            HStack {
                Text(label).font(.system(size:16,weight:.bold)).foregroundColor(isSelected ? .white : .black)
                Spacer()
                if isSelected { Image(systemName:"checkmark").font(.system(size:13,weight:.bold)).foregroundColor(.white) }
            }
            .padding(.horizontal,18).padding(.vertical,18).background(isSelected ? Color.black : Color.white).cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius:14).stroke(isSelected ? Color.black : Color(hex:"e4e4e7"),lineWidth:1.5))
        }
        .buttonStyle(PlainButtonStyle()).animation(.easeInOut(duration:0.15),value:isSelected)
    }
}

struct SelectionRowDetail: View {
    let title:String; let detail:String; let isSelected:Bool; let onTap:()->Void
    var body: some View {
        Button(action:onTap) {
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(.system(size:16,weight:.bold)).foregroundColor(isSelected ? .white : .black)
                Text(detail).font(.system(size:13)).foregroundColor(isSelected ? .white.opacity(0.58) : Color(hex:"8e8e93"))
            }
            .frame(maxWidth:.infinity,alignment:.leading).padding(18).background(isSelected ? Color.black : Color.white).cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius:14).stroke(isSelected ? Color.black : Color(hex:"e4e4e7"),lineWidth:1.5))
        }
        .buttonStyle(PlainButtonStyle()).animation(.easeInOut(duration:0.15),value:isSelected)
    }
}

// MARK: - HOME
struct ContentView: View {
    @State private var selectedExercise: Exercise? = nil
    @State private var showDetail = false
    @State private var showAISession = false
    var body: some View {
        NavigationView {
            ZStack {
                Color(hex:"f2f2f7").ignoresSafeArea()
                ScrollView {
                    VStack(alignment:.leading,spacing:0) {
                        VStack(alignment:.leading,spacing:4) {
                            Text(dayDateString()).font(.system(size:12,weight:.bold)).foregroundColor(Color(hex:"8e8e93")).tracking(2)
                            Text("Home Workout").font(.system(size:36,weight:.black)).foregroundColor(.black).tracking(-1)
                        }
                        .padding(.horizontal,20).padding(.top,20).padding(.bottom,16)
                        RecoveryCard().padding(.horizontal,20).padding(.bottom,12)
                        Button(action:{showAISession=true}) {
                            HStack {
                                VStack(alignment:.leading,spacing:4) {
                                    Text("Start AI Session").font(.system(size:18,weight:.black)).foregroundColor(.white)
                                    Text("Auto-detects exercise & counts reps").font(.system(size:12)).foregroundColor(.white.opacity(0.5))
                                }
                                Spacer()
                                ZStack {
                                    RoundedRectangle(cornerRadius:12).fill(Color.white.opacity(0.12)).frame(width:48,height:48)
                                    Image(systemName:"camera.fill").font(.system(size:18)).foregroundColor(.white)
                                }
                            }
                            .padding(18).background(Color.black).cornerRadius(18)
                        }
                        .buttonStyle(PlainButtonStyle()).padding(.horizontal,20).padding(.bottom,24)
                        ForEach(exerciseCategories) { cat in
                            VStack(alignment:.leading,spacing:0) {
                                HStack {
                                    Text("\(cat.emoji) \(cat.name)").font(.system(size:16,weight:.black)).foregroundColor(.black)
                                    Spacer()
                                    Text("\(cat.exercises.count) exercises").font(.system(size:11,weight:.semibold)).foregroundColor(Color(hex:"8e8e93"))
                                }
                                .padding(.horizontal,20).padding(.bottom,8)
                                VStack(spacing:0) {
                                    ForEach(cat.exercises.indices,id:\.self) { i in
                                        Button(action:{selectedExercise=cat.exercises[i];showDetail=true}) {
                                            ExerciseRow(exercise:cat.exercises[i],color:Color(hex:cat.color),isLast:i==cat.exercises.count-1)
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                }
                                .background(Color.white).cornerRadius(18).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,20)
                            }
                        }
                        Spacer(minLength:20)
                    }
                }
            }
            .navigationBarHidden(true)
        }
        .sheet(isPresented:$showDetail) { if let ex=selectedExercise { ExerciseDetailView(exercise:ex) } }
        .fullScreenCover(isPresented:$showAISession) { WorkoutView(exercise:exerciseCategories[0].exercises[0]) }
    }
    func dayDateString() -> String { let f=DateFormatter();f.dateFormat="EEE, MMM d";return f.string(from:Date()).uppercased() }
}

struct RecoveryCard: View {
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:16) {
                ZStack {
                    Circle().stroke(Color(hex:"f0f0f2"),lineWidth:6).frame(width:72,height:72)
                    Circle().trim(from:0,to:0.9).stroke(Color(hex:"22c55e"),style:StrokeStyle(lineWidth:6,lineCap:.round)).frame(width:72,height:72).rotationEffect(.degrees(-90))
                    VStack(spacing:1) {
                        Text("90%").font(.system(size:15,weight:.black)).foregroundColor(.black)
                        Text("READY").font(.system(size:7,weight:.bold)).foregroundColor(Color(hex:"8e8e93")).tracking(0.5)
                    }
                }
                VStack(alignment:.leading,spacing:6) {
                    Text("Recovery").font(.system(size:17,weight:.black)).foregroundColor(.black)
                    Text("Well rested. Great day for a home session.").font(.system(size:13)).foregroundColor(Color(hex:"8e8e93"))
                    HStack(spacing:5) {
                        Circle().fill(Color(hex:"22c55e")).frame(width:6,height:6)
                        Text("Last session: Yesterday").font(.system(size:11,weight:.bold)).foregroundColor(Color(hex:"16a34a"))
                    }
                }
                Spacer()
            }
            .padding(16)
            Divider()
            HStack(spacing:0) {
                ForEach([("247","Reps"),("12 days","Streak"),("4 sessions","This week")],id:\.0) { s in
                    VStack(spacing:3) {
                        Text(s.0).font(.system(size:17,weight:.black)).foregroundColor(.black)
                        Text(s.1).font(.system(size:10,weight:.semibold)).foregroundColor(Color(hex:"8e8e93"))
                    }
                    .frame(maxWidth:.infinity)
                    if s.1 != "This week" { Divider().frame(height:32) }
                }
            }
            .padding(.vertical,12)
        }
        .background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.05),radius:10,x:0,y:4)
    }
}

struct ExerciseRow: View {
    let exercise:Exercise; let color:Color; let isLast:Bool
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:13) {
                ZStack {
                    RoundedRectangle(cornerRadius:12).fill(color.opacity(0.1)).frame(width:42,height:42)
                    Image(systemName:exercise.icon).font(.system(size:17)).foregroundColor(color)
                }
                VStack(alignment:.leading,spacing:3) {
                    Text(exercise.name).font(.system(size:14,weight:.bold)).foregroundColor(.black)
                    Text(exercise.muscles).font(.system(size:11)).foregroundColor(Color(hex:"8e8e93"))
                    if exercise.equipment != "No Equipment" {
                        Text(exercise.equipment).font(.system(size:10,weight:.bold)).foregroundColor(color).padding(.horizontal,7).padding(.vertical,2).background(color.opacity(0.1)).cornerRadius(99)
                    }
                }
                Spacer()
                VStack(alignment:.trailing,spacing:5) {
                    Text("\(exercise.sets)×\(exercise.reps)").font(.system(size:13,weight:.bold)).foregroundColor(Color(hex:"3f3f46"))
                    HStack(spacing:3) {
                        ForEach(0..<min(exercise.sets,4),id:\.self) { _ in RoundedRectangle(cornerRadius:2).fill(Color(hex:"22c55e")).frame(width:14,height:4) }
                    }
                }
                Image(systemName:"chevron.right").font(.system(size:11)).foregroundColor(Color(hex:"c7c7cc"))
            }
            .padding(.horizontal,16).padding(.vertical,13)
            if !isLast { Divider().padding(.leading,71) }
        }
    }
}

// MARK: - EXERCISE DETAIL
struct ExerciseDetailView: View {
    let exercise: Exercise
    @Environment(\.dismiss) var dismiss
    @State private var showWorkout = false

    var body: some View {
        NavigationView {
            ZStack(alignment:.bottom) {
                Color.white.ignoresSafeArea()
                VStack(spacing:0) {
                    HStack {
                        Button(action:{dismiss()}) {
                            HStack(spacing:4){Image(systemName:"chevron.left");Text("Back")}.font(.system(size:15,weight:.semibold)).foregroundColor(Color(hex:"7c3aed"))
                        }
                        Spacer()
                        Image(systemName:"bookmark").font(.system(size:18)).foregroundColor(.black)
                    }
                    .padding(.horizontal,16).padding(.vertical,12)

                    ZStack(alignment:.bottom) {
                        Rectangle().fill(Color(hex:"f0f0f2")).frame(height:210)
                        Image(systemName:exercise.icon).font(.system(size:72)).foregroundColor(Color(hex:"71717a")).frame(maxWidth:.infinity,maxHeight:210)
                        HStack {
                            Label("AI Detected",systemImage:"camera.fill").font(.system(size:10,weight:.bold)).foregroundColor(.white).padding(.horizontal,10).padding(.vertical,5).background(Color.black.opacity(0.72)).cornerRadius(99)
                            Spacer()
                            Text("Form Tracked").font(.system(size:10,weight:.bold)).foregroundColor(.white.opacity(0.8)).padding(.horizontal,10).padding(.vertical,5).background(Color.black.opacity(0.72)).cornerRadius(99)
                        }.padding(12)
                    }

                    ScrollView {
                        VStack(alignment:.leading,spacing:0) {
                            VStack(alignment:.leading,spacing:8) {
                                Text(exercise.name).font(.system(size:28,weight:.black)).foregroundColor(.black).tracking(-0.5)
                                HStack(spacing:6) {
                                    PillBadge(text:exercise.equipment,color:Color(hex:"7c3aed"))
                                    PillBadge(text:exercise.muscles.components(separatedBy:" · ").first ?? "",color:Color(hex:"22c55e"))
                                }
                            }
                            .padding(.horizontal,16).padding(.vertical,16)

                            HStack(spacing:10) {
                                ForEach([("Sets","\(exercise.sets)"),("Reps",exercise.reps),("Rest","60s")],id:\.0) { item in
                                    VStack(spacing:4) {
                                        Text(item.1).font(.system(size:24,weight:.black)).foregroundColor(.black)
                                        Text(item.0.uppercased()).font(.system(size:9,weight:.bold)).foregroundColor(Color(hex:"8e8e93")).tracking(1)
                                    }
                                    .frame(maxWidth:.infinity).padding(.vertical,14).background(Color(hex:"f4f4f5")).cornerRadius(12)
                                }
                            }
                            .padding(.horizontal,16).padding(.top,16)

                            VStack(alignment:.leading,spacing:8) {
                                Text("Instructions").font(.system(size:16,weight:.bold)).foregroundColor(.black).padding(.top,20)
                                ForEach(instructionsFor(exercise.name).indices,id:\.self) { i in
                                    HStack(alignment:.top,spacing:12) {
                                        ZStack {
                                            Circle().fill(Color(hex:"7c3aed")).frame(width:22,height:22)
                                            Text("\(i+1)").font(.system(size:10,weight:.black)).foregroundColor(.white)
                                        }.padding(.top,1)
                                        Text(instructionsFor(exercise.name)[i]).font(.system(size:13)).foregroundColor(Color(hex:"3f3f46")).lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                                    }
                                }
                            }
                            .padding(.horizontal,16).padding(.bottom,110)
                        }
                    }
                }

                VStack(spacing:0) {
                    Divider()
                    Button(action:{showWorkout=true}) {
                        Text("Start Exercise").font(.system(size:17,weight:.black)).frame(maxWidth:.infinity).padding(.vertical,18).background(Color.black).foregroundColor(.white).cornerRadius(14)
                    }
                    .padding(.horizontal,16).padding(.vertical,14).background(Color.white)
                }
            }
            .navigationBarHidden(true)
        }
        .fullScreenCover(isPresented:$showWorkout) { WorkoutView(exercise:exercise) }
    }

    func instructionsFor(_ name: String) -> [String] {
        switch name {
        case "Push Up":                return ["Start in high plank, hands shoulder-width apart.","Lower chest to floor, elbows at 45°.","Push back up until arms fully extended.","Keep core tight, body in a straight line."]
        case "Wide Push Up":           return ["Place hands wider than shoulder-width.","Lower chest toward floor with control.","Keep elbows flared out to the sides.","Push back up and squeeze chest at top."]
        case "Diamond Push Up":        return ["Form a diamond shape with index fingers and thumbs.","Keep elbows close to your body throughout.","Lower chest to hands slowly.","Push up and feel the squeeze in your inner chest."]
        case "Incline Push Up":        return ["Place hands on a raised surface like a chair or step.","Walk feet back into a plank position.","Lower chest toward the surface.","Push back up targeting the upper chest."]
        case "Decline Push Up":        return ["Place feet on a raised surface, hands on floor.","Keep body in a straight line head to heels.","Lower chest toward floor with control.","Push back up for a lower chest focus."]
        case "Dumbbell Press":         return ["Lie on back, dumbbells at chest level.","Press dumbbells up until arms are fully extended.","Lower slowly back to chest level.","Keep wrists straight throughout the movement."]
        case "Dumbbell Fly":           return ["Lie on back, dumbbells extended above chest.","Lower arms out to the sides in a wide arc.","Keep a slight bend in the elbows throughout.","Bring dumbbells back together squeezing the chest."]
        case "Bicep Curl":             return ["Stand feet shoulder-width apart, dumbbells at sides.","Keep elbows pinned close to your body.","Curl weights up squeezing at the top.","Slowly lower back to starting position."]
        case "Hammer Curl":            return ["Hold dumbbells with a neutral grip, thumbs up.","Keep elbows close to your torso.","Curl weights up without rotating wrists.","Lower slowly and repeat."]
        case "Concentration Curl":     return ["Sit on a chair, rest elbow on inner thigh.","Curl the dumbbell up toward your shoulder.","Squeeze hard at the top.","Lower slowly for maximum tension."]
        case "Tricep Dip":             return ["Place hands on a sturdy chair behind you.","Slide hips off the edge, legs extended.","Lower body by bending elbows to 90°.","Push back up straightening arms fully."]
        case "Tricep Kickback":        return ["Hinge forward at hips, upper arm parallel to floor.","Keep elbow pinned to your side.","Extend forearm back until arm is straight.","Squeeze tricep at top, lower slowly."]
        case "Overhead Extension":     return ["Hold dumbbell with both hands overhead.","Keep elbows close to your head.","Lower dumbbell behind head by bending elbows.","Press back up to starting position."]
        case "Zottman Curl":           return ["Curl dumbbells up with palms facing up.","At the top rotate wrists so palms face down.","Lower slowly with palms facing down.","Rotate back and repeat for forearm strength."]
        case "Superman Hold":          return ["Lie face down, arms extended overhead.","Lift arms, chest, and legs off the ground simultaneously.","Squeeze your glutes and lower back.","Hold 2–3 seconds, lower and repeat."]
        case "Back Extension":         return ["Lie face down, hands behind your head.","Lift your chest off the floor using your back muscles.","Hold briefly at the top.","Lower slowly and repeat."]
        case "Reverse Snow Angel":     return ["Lie face down, arms at sides.","Lift arms slightly off the ground.","Sweep arms up overhead like a snow angel.","Reverse the motion back to start."]
        case "Dumbbell Row":           return ["Hinge forward at hips, back flat and parallel to floor.","Hold dumbbells with arms hanging down.","Pull dumbbells toward hips squeezing shoulder blades.","Lower slowly and repeat."]
        case "Dumbbell Deadlift":      return ["Stand with dumbbells in front of thighs.","Hinge at hips pushing them back.","Lower dumbbells along your legs to mid-shin.","Drive hips forward to return to standing."]
        case "Good Morning":           return ["Stand feet shoulder-width apart, hands behind head.","Hinge forward at hips keeping back straight.","Lower until you feel a hamstring stretch.","Drive hips forward to return to standing."]
        case "Pike Push Up":           return ["Start in downward dog position, hips high.","Bend elbows to lower head toward floor.","Keep your hips elevated throughout.","Press back up to starting position."]
        case "Lateral Raise":          return ["Stand with dumbbells at sides.","Raise arms out to the sides to shoulder height.","Keep a slight bend in the elbows.","Lower slowly with control."]
        case "Front Raise":            return ["Stand with dumbbells in front of thighs.","Raise arms straight in front to shoulder height.","Keep a slight bend in the elbows.","Lower slowly and repeat."]
        case "Shoulder Press":         return ["Hold dumbbells at shoulder height, palms forward.","Press dumbbells straight up overhead.","Fully extend arms without locking elbows.","Lower slowly back to shoulder height."]
        case "Rear Delt Fly":          return ["Hinge forward at hips, back flat.","Hold dumbbells hanging below chest.","Raise arms out to the sides squeezing rear delts.","Lower slowly and repeat."]
        case "Arnold Press":           return ["Start with dumbbells at chin, palms facing you.","Rotate palms outward as you press up overhead.","Fully extend arms at the top.","Reverse the motion back to start."]
        case "Squat":                  return ["Stand feet shoulder-width apart, toes slightly out.","Keep chest up and core braced throughout.","Lower until thighs are parallel to the ground.","Drive through heels to return to standing."]
        case "Jump Squat":             return ["Stand feet shoulder-width apart.","Lower into a squat position.","Explode upward jumping as high as possible.","Land softly and immediately lower into next squat."]
        case "Lunges":                 return ["Stand tall, take a big step forward.","Lower back knee toward the floor.","Keep front knee over your ankle.","Push through front heel to return to standing."]
        case "Reverse Lunge":          return ["Stand tall, step one foot back.","Lower back knee toward the floor.","Keep front knee over your ankle.","Push through front heel to return, switch sides."]
        case "Glute Bridge":           return ["Lie on back, knees bent, feet flat on floor.","Press through heels to lift hips toward ceiling.","Squeeze glutes hard at the top.","Lower slowly and repeat."]
        case "Single Leg Glute":       return ["Lie on back, one knee bent, other leg extended.","Press through the bent leg heel to lift hips.","Keep hips level throughout the movement.","Lower slowly and switch sides."]
        case "Wall Sit":               return ["Stand with back against a wall.","Slide down until thighs are parallel to the floor.","Keep knees directly over ankles.","Hold for the prescribed time breathing steadily."]
        case "Calf Raise":             return ["Stand with feet hip-width apart.","Rise up onto the balls of your feet.","Hold briefly at the top squeezing calves.","Lower slowly back to starting position."]
        case "Dumbbell Squat":         return ["Hold dumbbells at sides or at shoulders.","Stand feet shoulder-width apart.","Lower into a squat keeping chest tall.","Drive through heels to return to standing."]
        case "Sumo Squat":             return ["Stand with feet wide, toes pointed out at 45°.","Keep chest up and back straight.","Lower until thighs are parallel to floor.","Drive through heels and squeeze glutes at top."]
        case "Plank":                  return ["Start in push up position on forearms.","Keep body in a straight line head to heels.","Engage core and squeeze glutes.","Breathe steadily and hold for prescribed time."]
        case "Side Plank":             return ["Lie on side, prop up on one forearm.","Stack feet or stagger them for balance.","Lift hips to form a straight line.","Hold engaging your obliques the whole time."]
        case "Crunches":               return ["Lie on back, knees bent, hands behind head.","Lift shoulders off the floor using your abs.","Don't pull on your neck.","Lower slowly and repeat."]
        case "Bicycle Crunch":         return ["Lie on back, hands behind head, legs raised.","Bring right elbow toward left knee.","Extend right leg while rotating.","Alternate sides in a pedaling motion."]
        case "Leg Raise":              return ["Lie flat on back, legs straight.","Keep lower back pressed to floor.","Raise legs to 90° slowly.","Lower legs back down without touching floor."]
        case "Mountain Climber":       return ["Start in a high plank position.","Drive right knee toward chest.","Quickly switch legs in a running motion.","Keep hips level and core tight throughout."]
        case "Russian Twist":          return ["Sit with knees bent, lean back slightly.","Lift feet off the floor for extra challenge.","Rotate torso side to side.","Keep core engaged throughout the movement."]
        case "Dead Bug":               return ["Lie on back, arms extended to ceiling.","Knees bent at 90°, shins parallel to floor.","Extend opposite arm and leg toward floor.","Return to start and switch sides."]
        case "Flutter Kicks":          return ["Lie on back, hands under glutes.","Lift legs slightly off the floor.","Alternate kicking legs up and down.","Keep lower back pressed to the floor."]
        case "V-Up":                   return ["Lie flat on back, arms overhead.","Simultaneously lift legs and torso.","Reach hands toward feet at the top.","Lower back down slowly and repeat."]
        case "Jumping Jacks":          return ["Stand with feet together, arms at sides.","Jump feet out while raising arms overhead.","Jump feet back together lowering arms.","Maintain a steady rhythm throughout."]
        case "Burpees":                return ["Stand then drop hands to floor.","Jump feet back into a plank position.","Do a push up, then jump feet forward.","Explode upward with arms overhead."]
        case "High Knees":             return ["Stand tall with feet hip-width apart.","Run in place driving knees up to waist height.","Pump arms in opposition to legs.","Maintain a fast but controlled pace."]
        case "Jump Rope":              return ["Hold handles lightly, rope behind you.","Swing rope overhead and jump as it passes feet.","Land softly on the balls of your feet.","Keep jumps small and maintain rhythm."]
        case "Box Step Up":            return ["Stand in front of a chair or step.","Step up with right foot, then left.","Step down with right foot, then left.","Alternate which foot leads each rep."]
        case "Skaters":                return ["Start in a slight squat, weight on right foot.","Leap sideways to the left landing on left foot.","Swing right leg behind left.","Immediately leap back to the right and repeat."]
        case "Tadasana":               return ["Stand with feet together, arms at sides.","Distribute weight evenly across both feet.","Lengthen spine, roll shoulders back and down.","Breathe deeply and hold with full body awareness."]
        case "Vrikshasana":            return ["Stand on one foot, bend other knee outward.","Place sole of foot on inner thigh or calf (not knee).","Bring hands to prayer or raise overhead.","Fix gaze on a point and breathe steadily."]
        case "Virabhadrasana I":       return ["Step one foot forward into a wide lunge.","Back foot turns out at 45°, heel grounded.","Bend front knee to 90°, knee over ankle.","Raise arms overhead, palms facing each other."]
        case "Virabhadrasana II":      return ["Step feet wide apart, arms extended to sides.","Turn front foot out 90°, back foot slightly in.","Bend front knee over ankle, gaze over front hand.","Keep hips open and chest broad."]
        case "Virabhadrasana III":     return ["From Warrior I, hinge forward over front leg.","Lift back leg as you lower torso parallel to floor.","Extend arms forward or along sides.","Hold and breathe, return slowly and switch."]
        case "Trikonasana":            return ["Stand wide, arms out. Turn right foot out 90°.","Exhale, extend right arm down toward right shin.","Left arm reaches straight up, gaze upward.","Hold 30 seconds, repeat other side."]
        case "Ardha Chandrasana":      return ["From Triangle, bend front knee and place hand on floor.","Lift back leg parallel to the ground.","Open hips and chest to the side.","Extend top arm upward and hold steadily."]
        case "Natarajasana":           return ["Stand on one leg, bend other knee behind you.","Reach same-side hand to hold the ankle.","Lean forward extending opposite arm ahead.","Kick foot into hand to lift leg higher."]
        case "Uttanasana":             return ["Stand with feet hip-width apart.","Exhale and hinge forward from the hips.","Let head and arms hang heavy.","Bend knees slightly if hamstrings are tight."]
        case "Adho Mukha Svanasana":   return ["Start on hands and knees, hands shoulder-width.","Tuck toes, lift hips up and back into an inverted V.","Press hands firmly, elongate spine.","Pedal the heels to stretch calves and hold."]
        case "Prasarita":              return ["Step feet wide apart.","Hinge forward at hips, hands to floor.","Walk hands back between feet.","Let head hang and breathe into the stretch."]
        case "Padmasana":              return ["Sit cross-legged on your mat.","Place each foot on the opposite thigh if possible.","Rest hands on knees, spine tall.","Close eyes and breathe deeply for 3 minutes."]
        case "Sukhasana":              return ["Sit cross-legged comfortably on your mat.","Rest hands on knees, palms up or down.","Elongate spine and relax shoulders.","Close eyes and breathe deeply."]
        case "Paschimottanasana":      return ["Sit with legs extended straight ahead.","Inhale, reach arms overhead lengthening spine.","Exhale, fold forward reaching for feet.","Hold ankles or shins and breathe into the stretch."]
        case "Janu Sirsasana":         return ["Sit with one leg extended, other foot to inner thigh.","Inhale and lengthen spine.","Exhale and fold toward extended leg.","Hold and breathe, then switch sides."]
        case "Ardha Matsyendrasana":   return ["Sit with legs extended, cross right foot over left knee.","Place right hand behind you, left elbow outside right knee.","Inhale to lengthen, exhale to twist deeper.","Hold and switch sides."]
        case "Bhujangasana":           return ["Lie face down, hands under shoulders.","Press tops of feet into mat.","Inhale and lift chest, elbows slightly bent.","Draw shoulders back away from ears and hold."]
        case "Ustrasana":              return ["Kneel with hips over knees, toes tucked.","Place hands on lower back fingers pointing down.","Inhale, lift chest and arch back.","Reach hands to heels if possible and hold."]
        case "Dhanurasana":            return ["Lie face down, bend knees and reach for ankles.","Inhale and kick feet into hands lifting chest.","Draw thighs off the floor.","Hold and breathe rocking gently if desired."]
        case "Setu Bandhasana":        return ["Lie on back, knees bent, feet flat near glutes.","Press feet into floor and lift hips toward ceiling.","Interlace fingers beneath you and press arms down.","Hold squeezing glutes and breathe steadily."]
        case "Balasana":               return ["Kneel and sit back toward heels.","Fold forward, arms extended or alongside body.","Rest forehead on mat and close eyes.","Breathe deeply into your back for 60 seconds."]
        case "Supta Baddha":           return ["Lie on back, bring soles of feet together.","Let knees fall open to the sides.","Place hands on belly or extend overhead.","Breathe deeply and hold for 2 minutes."]
        case "Savasana":               return ["Lie flat on your back, legs slightly apart.","Arms at sides, palms facing up.","Close eyes and release all muscle tension.","Breathe naturally and rest completely for 5 minutes."]
        case "Surya Namaskar":         return ["Begin in Tadasana, hands in prayer at heart.","Inhale sweep arms overhead, exhale fold forward.","Step back to plank, lower through Chaturanga.","Inhale Upward Dog, exhale Downward Dog.","Step forward, rise up and return to prayer."]
        case "Cat-Cow":                return ["Start on hands and knees, wrists under shoulders.","Inhale — drop belly, lift head and tailbone (Cow).","Exhale — round spine, tuck chin and tailbone (Cat).","Flow between the two with your breath."]
        default: return ["Get into the starting position for this exercise.","Maintain proper form and controlled breathing.","Complete the full range of motion each rep.","Rest between sets as needed."]
        }
    }
}

struct PillBadge: View {
    let text:String; let color:Color
    var body: some View {
        Text(text).font(.system(size:11,weight:.bold)).foregroundColor(color).padding(.horizontal,10).padding(.vertical,4).background(color.opacity(0.1)).cornerRadius(99)
    }
}

// MARK: - WORKOUT VIEW (Real Camera)
struct WorkoutView: View {
    let exercise: Exercise
    @Environment(\.dismiss) var dismiss
    @StateObject private var camera = CameraManager()
    @State private var currentSet = 1
    @State private var elapsedSecs = 0
    @State private var clockTimer: Timer? = nil
    var timeString: String { String(format:"%02d:%02d",elapsedSecs/60,elapsedSecs%60) }

    var body: some View {
        ZStack {
            CameraPreview(manager: camera).ignoresSafeArea()
            GeometryReader { geo in
                RealSkeletonOverlay(joints: camera.poseResult.joints, frameSize: geo.size, isGoodForm: camera.poseResult.isGoodForm)
            }.ignoresSafeArea()

            VStack {
                HStack {
                    Button(action:{stopAll();dismiss()}) {
                        ZStack {
                            RoundedRectangle(cornerRadius:12).fill(Color.white.opacity(0.15)).frame(width:40,height:40)
                            Image(systemName:"xmark").font(.system(size:14,weight:.semibold)).foregroundColor(.white)
                        }
                    }
                    Spacer()
                    HStack(spacing:8) {
                        Circle().fill(Color.red).frame(width:6,height:6)
                        Text(timeString).font(.system(size:15,weight:.medium,design:.monospaced)).foregroundColor(.white)
                    }
                    .padding(.horizontal,16).padding(.vertical,8).background(Color.black.opacity(0.4)).cornerRadius(22)
                    Spacer()
                    HStack(spacing:5) {
                        Circle().fill(Color(hex:"22c55e")).frame(width:5,height:5)
                        Text("LIVE").font(.system(size:10,weight:.black,design:.monospaced)).foregroundColor(.white).tracking(1.5)
                    }
                    .padding(.horizontal,12).padding(.vertical,8).background(Color.black.opacity(0.4)).cornerRadius(10)
                }
                .padding(.horizontal,16).padding(.top,60)
                Spacer()
                HStack(spacing:8) {
                    Circle().fill(camera.poseResult.isGoodForm ? Color(hex:"22c55e") : Color(hex:"ef4444")).frame(width:7,height:7)
                    Text(camera.poseResult.isGoodForm ? "GOOD FORM" : "FIX YOUR FORM")
                        .font(.system(size:12,weight:.black))
                        .foregroundColor(camera.poseResult.isGoodForm ? Color(hex:"22c55e") : Color(hex:"ef4444")).tracking(1)
                }
                .padding(.horizontal,20).padding(.vertical,9)
                .background((camera.poseResult.isGoodForm ? Color(hex:"22c55e") : Color(hex:"ef4444")).opacity(0.2))
                .overlay(RoundedRectangle(cornerRadius:30).stroke((camera.poseResult.isGoodForm ? Color(hex:"22c55e") : Color(hex:"ef4444")).opacity(0.5),lineWidth:1.5))
                .cornerRadius(30).padding(.bottom,14)
            }

            VStack {
                Spacer()
                VStack(spacing:12) {
                    HStack(alignment:.top) {
                        VStack(alignment:.leading,spacing:4) {
                            Text("DETECTED EXERCISE").font(.system(size:10,weight:.bold)).foregroundColor(.white.opacity(0.4)).tracking(1.5)
                            Text(camera.poseResult.joints.isEmpty ? exercise.name : camera.poseResult.displayName)
                                .font(.system(size:24,weight:.black)).foregroundColor(.white).tracking(-0.5)
                            HStack(spacing:4) {
                                Text("Auto-detected ·").font(.system(size:11)).foregroundColor(.white.opacity(0.35))
                                Text("\(Int(camera.poseResult.confidence*100))% confidence").font(.system(size:11,weight:.bold)).foregroundColor(Color(hex:"c4b5fd"))
                            }
                        }
                        Spacer()
                        VStack(alignment:.trailing,spacing:2) {
                            Text("REPS").font(.system(size:10,weight:.bold)).foregroundColor(.white.opacity(0.4)).tracking(1.5)
                            Text("\(camera.poseResult.reps)").font(.system(size:56,weight:.black)).foregroundColor(.white).tracking(-2).monospacedDigit()
                        }
                    }

                    HStack(spacing:8) {
                        Text("SET").font(.system(size:10,weight:.bold)).foregroundColor(.white.opacity(0.28)).tracking(1.5)
                        ForEach(1...exercise.sets,id:\.self) { i in
                            RoundedRectangle(cornerRadius:2).fill(i==currentSet ? Color(hex:"7c3aed") : (i<currentSet ? Color(hex:"7c3aed").opacity(0.4) : Color.white.opacity(0.1))).frame(width:i==currentSet ? 22:12,height:4)
                        }
                        Text("\(currentSet) of \(exercise.sets)").font(.system(size:11)).foregroundColor(.white.opacity(0.2))
                    }

                    HStack(spacing:8) {
                        ForEach([("Elbow","\(camera.poseResult.elbowAngle)°"),("Shoulder","\(camera.poseResult.shoulderAngle)°"),("Hip","\(camera.poseResult.hipAngle)°")],id:\.0) { a in
                            VStack(alignment:.leading,spacing:4) {
                                Text(a.1).font(.system(size:16,weight:.black,design:.monospaced)).foregroundColor(Color(hex:"c4b5fd"))
                                Text(a.0.uppercased()).font(.system(size:8,weight:.bold)).foregroundColor(.white.opacity(0.3)).tracking(0.8)
                            }
                            .frame(maxWidth:.infinity,alignment:.leading).padding(10).background(Color.white.opacity(0.06)).overlay(RoundedRectangle(cornerRadius:10).stroke(Color.white.opacity(0.08),lineWidth:1)).cornerRadius(10)
                        }
                    }

                    HStack(spacing:10) {
                        ZStack {
                            RoundedRectangle(cornerRadius:9).fill(Color(hex:"7c3aed").opacity(0.25)).frame(width:30,height:30)
                            Image(systemName:"bolt.fill").font(.system(size:12)).foregroundColor(Color(hex:"a78bfa"))
                        }
                        Text(camera.poseResult.feedback.isEmpty ? "Get into position to begin" : camera.poseResult.feedback).font(.system(size:13)).foregroundColor(.white.opacity(0.75)).lineLimit(2).fixedSize(horizontal:false,vertical:true)
                    }
                    .padding(12).background(Color(hex:"7c3aed").opacity(0.12)).overlay(RoundedRectangle(cornerRadius:12).stroke(Color(hex:"7c3aed").opacity(0.2),lineWidth:1)).cornerRadius(12)

                    HStack(spacing:12) {
                        Button(action:{camera.resetReps()}) {
                            Text("Reset Reps").font(.system(size:13,weight:.bold)).frame(maxWidth:.infinity).padding(.vertical,14).foregroundColor(.white.opacity(0.7)).background(Color.white.opacity(0.08)).overlay(RoundedRectangle(cornerRadius:13).stroke(Color.white.opacity(0.12),lineWidth:1)).cornerRadius(13)
                        }
                        Button(action:{stopAll();dismiss()}) {
                            Text("End Session").font(.system(size:13,weight:.bold)).frame(maxWidth:.infinity).padding(.vertical,14).foregroundColor(Color(hex:"f87171")).background(Color(hex:"ef4444").opacity(0.1)).overlay(RoundedRectangle(cornerRadius:13).stroke(Color(hex:"ef4444").opacity(0.22),lineWidth:1.5)).cornerRadius(13)
                        }
                    }
                }
                .padding(16).background(Color(hex:"080810").opacity(0.92)).overlay(Rectangle().fill(Color.white.opacity(0.06)).frame(height:1),alignment:.top)
            }
        }
        .ignoresSafeArea()
        .onAppear { camera.start(); clockTimer=Timer.scheduledTimer(withTimeInterval:1,repeats:true){_ in elapsedSecs+=1} }
        .onDisappear { stopAll() }
    }
    func stopAll() { camera.stop(); clockTimer?.invalidate() }
}

// MARK: - PROGRESS
struct ProgressTabView: View {
    let bars:[(String,Double)] = [("M",0.52),("T",0.88),("W",0.65),("T",1.0),("F",0.75),("S",0.9),("S",0.0)]
    let muscles:[(String,Double,String)] = [("Chest",0.82,"7c3aed"),("Arms",0.68,"0ea5e9"),("Legs",0.55,"22c55e"),("Core",0.44,"f59e0b"),("Back",0.32,"ec4899")]
    let sessions = [(date:"Today",desc:"Bicep Curl · Push Up · Plank",reps:47,dur:"18m",cal:142,icon:"figure.arms.open"),(date:"Yesterday",desc:"Squat · Lunge · Glute Bridge",reps:62,dur:"24m",cal:198,icon:"figure.strengthtraining.traditional"),(date:"Apr 25",desc:"Dumbbell Row · Superman Hold",reps:38,dur:"15m",cal:117,icon:"figure.arms.open")]
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    VStack(alignment:.leading,spacing:4) {
                        Text(monthStr()).font(.system(size:12,weight:.bold)).foregroundColor(Color(hex:"8e8e93")).tracking(2)
                        Text("Progress").font(.system(size:36,weight:.black)).foregroundColor(.black).tracking(-1)
                    }
                    .padding(.horizontal,20).padding(.top,20).padding(.bottom,16)
                    ZStack {
                        RoundedRectangle(cornerRadius:20).fill(Color.black)
                        HStack(alignment:.bottom) {
                            VStack(alignment:.leading,spacing:4) {
                                Text("CURRENT STREAK").font(.system(size:10,weight:.bold)).foregroundColor(.white.opacity(0.38)).tracking(2)
                                HStack(alignment:.bottom,spacing:4) {
                                    Text("12").font(.system(size:52,weight:.black)).foregroundColor(.white).tracking(-2)
                                    Text("days").font(.system(size:20)).foregroundColor(.white.opacity(0.4)).padding(.bottom,8)
                                }
                                Text("Personal best: 21 days 🔥").font(.system(size:12)).foregroundColor(.white.opacity(0.4))
                            }
                            Spacer()
                            VStack(alignment:.trailing,spacing:14) {
                                ForEach([("1,247","TOTAL REPS"),("34","SESSIONS")],id:\.0) { s in
                                    VStack(alignment:.trailing,spacing:2) {
                                        Text(s.0).font(.system(size:22,weight:.black)).foregroundColor(.white)
                                        Text(s.1).font(.system(size:9,weight:.bold)).foregroundColor(.white.opacity(0.35)).tracking(1)
                                    }
                                }
                            }
                        }.padding(20)
                    }
                    .padding(.horizontal,20).padding(.bottom,12)
                    VStack(alignment:.leading,spacing:16) {
                        HStack {
                            VStack(alignment:.leading,spacing:2) {
                                Text("Weekly Volume").font(.system(size:17,weight:.black)).foregroundColor(.black)
                                HStack(alignment:.bottom,spacing:4) {
                                    Text("3,260").font(.system(size:28,weight:.black)).foregroundColor(.black).tracking(-1)
                                    Text("↑ 18%").font(.system(size:13,weight:.bold)).foregroundColor(Color(hex:"22c55e")).padding(.bottom,4)
                                }
                            }
                            Spacer()
                            Text("lbs lifted").font(.system(size:11)).foregroundColor(Color(hex:"8e8e93"))
                        }
                        HStack(alignment:.bottom,spacing:8) {
                            ForEach(bars.indices,id:\.self) { i in
                                VStack(spacing:6) {
                                    RoundedRectangle(cornerRadius:4).fill(i==3 ? Color.black : (bars[i].1>0 ? Color(hex:"e4e4e7") : Color(hex:"f4f4f5"))).frame(maxWidth:.infinity).frame(height:bars[i].1>0 ? max(CGFloat(bars[i].1)*80,3) : 3)
                                    Text(bars[i].0).font(.system(size:10,weight:.bold)).foregroundColor(i==3 ? .black : Color(hex:"a1a1aa"))
                                }
                            }
                        }
                        .frame(height:100,alignment:.bottom)
                    }
                    .padding(20).background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,12)
                    VStack(alignment:.leading,spacing:14) {
                        Text("Muscle Focus").font(.system(size:17,weight:.black)).foregroundColor(.black)
                        ForEach(muscles,id:\.0) { m in
                            VStack(spacing:6) {
                                HStack {
                                    Text(m.0).font(.system(size:13,weight:.bold)).foregroundColor(.black)
                                    Spacer()
                                    Text("\(Int(m.1*30)) sets").font(.system(size:12)).foregroundColor(Color(hex:"8e8e93"))
                                }
                                GeometryReader { geo in
                                    ZStack(alignment:.leading) {
                                        RoundedRectangle(cornerRadius:3).fill(Color(hex:"f0f0f2")).frame(height:5)
                                        RoundedRectangle(cornerRadius:3).fill(Color(hex:m.2)).frame(width:geo.size.width*m.1,height:5)
                                    }
                                }.frame(height:5)
                            }
                        }
                    }
                    .padding(20).background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,12)
                    VStack(alignment:.leading,spacing:14) {
                        Text("Recent Sessions").font(.system(size:17,weight:.black)).foregroundColor(.black)
                        ForEach(sessions,id:\.date) { s in
                            HStack(spacing:12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius:13).fill(Color(hex:"f4f4f5")).frame(width:46,height:46)
                                    Image(systemName:s.icon).font(.system(size:18)).foregroundColor(Color(hex:"71717a"))
                                }
                                VStack(alignment:.leading,spacing:3) {
                                    Text(s.date).font(.system(size:13,weight:.bold)).foregroundColor(.black)
                                    Text(s.desc).font(.system(size:11)).foregroundColor(Color(hex:"8e8e93")).lineLimit(1)
                                }
                                Spacer()
                                VStack(alignment:.trailing,spacing:3) {
                                    Text("\(s.reps) reps").font(.system(size:14,weight:.black)).foregroundColor(.black)
                                    Text("\(s.dur) · \(s.cal) kcal").font(.system(size:11,weight:.semibold)).foregroundColor(Color(hex:"22c55e"))
                                }
                            }
                            if s.date != sessions.last?.date { Divider() }
                        }
                    }
                    .padding(20).background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,30)
                }
            }
            .background(Color(hex:"f2f2f7").ignoresSafeArea()).navigationBarHidden(true)
        }
    }
    func monthStr() -> String { let f=DateFormatter();f.dateFormat="MMMM yyyy";return f.string(from:Date()).uppercased() }
}

// MARK: - TRAIN
struct TrainView: View {
    @State private var showWorkout = false
    var body: some View {
        NavigationView {
            ZStack {
                Color(hex:"f2f2f7").ignoresSafeArea()
                VStack(spacing:24) {
                    Image(systemName:"camera.fill").font(.system(size:52)).foregroundColor(Color(hex:"7c3aed"))
                    VStack(spacing:8) {
                        Text("AI Session").font(.system(size:28,weight:.black)).foregroundColor(.black)
                        Text("Point your camera at your full body.\nPoise auto-detects exercise and counts reps.").font(.system(size:15)).foregroundColor(Color(hex:"8e8e93")).multilineTextAlignment(.center).padding(.horizontal,40)
                    }
                    Button(action:{showWorkout=true}) {
                        HStack {
                            Image(systemName:"camera.fill")
                            Text("Start Session").font(.system(size:17,weight:.black))
                        }
                        .frame(maxWidth:.infinity).padding(.vertical,18).background(Color(hex:"7c3aed")).foregroundColor(.white).cornerRadius(14).shadow(color:Color(hex:"7c3aed").opacity(0.4),radius:12,x:0,y:6)
                    }
                    .padding(.horizontal,30)
                }
            }
            .navigationBarHidden(true)
        }
        .fullScreenCover(isPresented:$showWorkout) { WorkoutView(exercise:exerciseCategories[0].exercises[0]) }
    }
}

// MARK: - PROFILE
struct ProfileView: View {
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = true
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing:0) {
                    VStack(spacing:12) {
                        ZStack {
                            Circle().fill(Color(hex:"7c3aed").opacity(0.1)).frame(width:80,height:80)
                            Text("AJ").font(.system(size:28,weight:.black)).foregroundColor(Color(hex:"7c3aed"))
                        }
                        Text("Anuroop").font(.system(size:22,weight:.black)).foregroundColor(.black)
                        Text("Building strength · Intermediate").font(.system(size:13)).foregroundColor(Color(hex:"8e8e93"))
                    }
                    .padding(.top,40).padding(.bottom,28)
                    HStack(spacing:0) {
                        ForEach([("34","Sessions"),("1,247","Total Reps"),("12","Day Streak")],id:\.0) { s in
                            VStack(spacing:4) {
                                Text(s.0).font(.system(size:22,weight:.black)).foregroundColor(.black)
                                Text(s.1).font(.system(size:10,weight:.semibold)).foregroundColor(Color(hex:"8e8e93")).tracking(1)
                            }
                            .frame(maxWidth:.infinity)
                            if s.1 != "Day Streak" { Divider().frame(height:40) }
                        }
                    }
                    .padding(20).background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,20)
                    VStack(spacing:0) {
                        ForEach([("person.fill","Edit Profile",false),("bell.fill","Notifications",false),("lock.fill","Privacy",false),("star.fill","Rate POISE",false),("rectangle.portrait.and.arrow.right","Sign Out",true)],id:\.1) { item in
                            Button(action:{if item.2{hasCompletedOnboarding=false}}) {
                                HStack(spacing:14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius:8).fill(item.2 ? Color.red.opacity(0.1) : Color(hex:"f4f4f5")).frame(width:34,height:34)
                                        Image(systemName:item.0).font(.system(size:14)).foregroundColor(item.2 ? .red : Color(hex:"3f3f46"))
                                    }
                                    Text(item.1).font(.system(size:15,weight:.semibold)).foregroundColor(item.2 ? .red : .black)
                                    Spacer()
                                    Image(systemName:"chevron.right").font(.system(size:12)).foregroundColor(Color(hex:"c7c7cc"))
                                }
                                .padding(.horizontal,16).padding(.vertical,13)
                            }
                            .buttonStyle(PlainButtonStyle())
                            if !item.2 { Divider().padding(.leading,64) }
                        }
                    }
                    .background(Color.white).cornerRadius(20).shadow(color:.black.opacity(0.04),radius:10,x:0,y:4).padding(.horizontal,20).padding(.bottom,40)
                }
            }
            .background(Color(hex:"f2f2f7").ignoresSafeArea()).navigationBarHidden(true)
        }
    }
}
