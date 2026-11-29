---
name: game-dev
description: Allgemeine Game Development Prinzipien - Architecture, Patterns, Math, Physics, AI, Audio, Tools, Pipeline, Production, Platforms, Engines (Unity, Unreal, Godot, Custom)
---

# Game Development Skill

Umfassender Skill für professionelle Game-Entwicklung – engine-agnostisch, plattformübergreifend.

## Game Architecture Patterns

### Core Loop
```
┌─────────────┐
│  Initialize │
└──────┬──────┘
       ▼
┌─────────────┐     ┌─────────────┐
│  Process    │────▶│  Fixed      │──┐
│  Input      │     │  Update     │  │
└─────────────┘     │ (Physics,   │  │
       ▲            │  Logic, AI) │  │
       │            └──────┬──────┘  │
       │                   │         │
       │            ┌──────▼──────┐  │
       │            │  Variable   │  │
       └───────────│  Update     │──┘
                    │ (Animation, │
                    │  Particles, │
                    │  UI)        │
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │   Render    │
                    └──────┬──────┘
                           │
                    ┌──────▼──────┐
                    │  Present /  │
                    │  Swap Buffer│
                    └─────────────┘
```

### Fixed Timestep (Industry Standard)
```cpp
// C++ Example
const double FIXED_DT = 1.0 / 60.0;
double accumulator = 0.0;
double currentTime = getTime();

while (running) {
    double newTime = getTime();
    double frameTime = newTime - currentTime;
    currentTime = newTime;
    
    accumulator += frameTime;
    
    while (accumulator >= FIXED_DT) {
        fixedUpdate(FIXED_DT);  // Physics, Game Logic
        accumulator -= FIXED_DT;
    }
    
    double alpha = accumulator / FIXED_DT;  // Interpolation
    update(frameTime, alpha);               // Animation, Visuals
    render(alpha);
}
```

### Game State Machine
```csharp
// C# Example
public enum GameState { Boot, Menu, Loading, Playing, Paused, GameOver, Credits }

public class GameStateMachine {
    private GameState currentState;
    private Dictionary<GameState, IGameState> states = new();
    
    public void ChangeState(GameState newState) {
        states[currentState]?.Exit();
        currentState = newState;
        states[currentState]?.Enter();
    }
    
    public void Update(float dt) => states[currentState]?.Update(dt);
    public void FixedUpdate(float dt) => states[currentState]?.FixedUpdate(dt);
}

public interface IGameState {
    void Enter();
    void Exit();
    void Update(float dt);
    void FixedUpdate(float dt);
}
```

## Entity Component System (ECS)

### Architecture Comparison
| Approach | Pros | Cons | Best For |
|----------|------|------|----------|
| **Traditional OOP** | Intuitive, Encapsulation | Deep hierarchies, Rigid | Small projects, UI |
| **Component-Based** | Flexible, Reusable | Can be messy | Unity-style, Medium projects |
| **Pure ECS (Archetype)** | Cache-friendly, Parallelizable | Steep learning curve | High-perf, DOTS, Bevy, Flecs |
| **ECS-lite (Bitset)** | Simple, Fast enough | Less optimization | Indie, Custom engines |

### ECS Core Concepts
```rust
// Rust/Bevy Style
// Entity = u32 (just an ID)
// Component = Struct (data only)
// System = Function (logic on queries)

#[derive(Component)]
struct Transform { position: Vec3, rotation: Quat, scale: Vec3 }

#[derive(Component)]
struct Velocity { value: Vec3 }

#[derive(Component)]
struct Health { current: f32, max: f32 }

// System - runs on all entities with Transform + Velocity
fn movement_system(mut query: Query<(&mut Transform, &Velocity)>, time: Res<Time>) {
    for (mut transform, velocity) in query.iter_mut() {
        transform.position += velocity.value * time.delta_seconds();
    }
}
```

## Math Foundations

### Vectors & Matrices
```cpp
// Essential Operations
struct Vec3 { float x, y, z; }

Vec3 operator+(Vec3 a, Vec3 b) { return {a.x+b.x, a.y+b.y, a.z+b.z}; }
Vec3 operator-(Vec3 a, Vec3 b) { return {a.x-b.x, a.y-b.y, a.z-b.z}; }
Vec3 operator*(Vec3 a, float s) { return {a.x*s, a.y*s, a.z*s}; }

float dot(Vec3 a, Vec3 b) { return a.x*b.x + a.y*b.y + a.z*b.z; }
Vec3 cross(Vec3 a, Vec3 b) { return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x}; }
float length(Vec3 v) { return sqrt(dot(v,v)); }
Vec3 normalize(Vec3 v) { return v * (1.0f/length(v)); }

// Quaternion (Rotation)
struct Quat { float x, y, z, w; }
Quat fromAxisAngle(Vec3 axis, float angle) { ... }
Vec3 rotate(Quat q, Vec3 v) { ... }
Quat slerp(Quat a, Quat b, float t) { ... }

// Transform Matrix (4x4 column-major)
Mat4 translate(Vec3 t) { ... }
Mat4 rotate(Quat q) { ... }
Mat4 scale(Vec3 s) { ... }
Mat4 TRS(Vec3 t, Quat r, Vec3 s) { return translate(t) * rotate(r) * scale(s); }
```

### Useful Math Functions
```cpp
// Interpolation
float lerp(float a, float b, float t) { return a + (b - a) * t; }
Vec3 lerp(Vec3 a, Vec3 b, float t) { return a + (b - a) * t; }
Quat slerp(Quat a, Quat b, float t) { ... }

// Easing
float easeInOutCubic(float t) { return t < 0.5 ? 4*t*t*t : 1 - pow(-2*t+2, 3)/2; }
float smoothstep(float t) { return t*t*(3-2*t); }

// Geometry
bool rayAABB(Vec3 origin, Vec3 dir, AABB box, out float t) { ... }
bool sphereAABB(Vec3 center, float radius, AABB box) { ... }
Vec3 closestPointOnAABB(Vec3 point, AABB box) { ... }

// Random
float random(float min, float max) { return min + (max-min)*rand(); }
Vec3 randomInSphere(float radius) { ... }
Vec3 randomOnSphere(float radius) { ... }
```

## Physics Integration

### Collision Detection Phases
```
Broad Phase (Spatial Partitioning)
    │
    ├── Grid / Uniform Grid          ← Simple, fixed world
    ├── Quadtree (2D) / Octree (3D)  ← Dynamic, varying density
    ├── Sweep and Prune              ← Coherent motion
    └── BVH (Bounding Volume Hier)   ← Complex static geometry
    │
    ▼
Narrow Phase (Exact Testing)
    │
    ├── Circle vs Circle
    ├── AABB vs AABB
    ├── OBB vs OBB (SAT)
    ├── Capsule vs Capsule
    ├── Convex vs Convex (GJK/EPA)
    └── Mesh vs Mesh (Triangle)
    │
    ▼
Collision Resolution
    │
    ├── Impulse-based (Rigid Body)
    ├── Constraint-based (Joints)
    ├── Position-based (PBD/XPBD)
    └── Continuous (CCD)
```

### Rigid Body Dynamics (Simplified)
```cpp
struct RigidBody {
    Vec3 position, velocity, angularVelocity;
    Quat rotation;
    float mass, invMass;
    Mat3 inertiaTensor, invInertiaTensor;
    Vec3 force, torque;
    float restitution, friction;
};

void integrate(RigidBody& body, float dt) {
    // Linear
    body.velocity += body.force * body.invMass * dt;
    body.position += body.velocity * dt;
    body.force = {0,0,0};
    
    // Angular
    body.angularVelocity += body.invInertiaTensor * body.torque * dt;
    body.rotation = normalize(body.rotation + Quat(0, body.angularVelocity * 0.5f * dt) * body.rotation);
    body.torque = {0,0,0};
}

// Collision Response (Impulse)
void resolveCollision(RigidBody& a, RigidBody& b, Contact contact) {
    Vec3 relativeVel = b.velocity - a.velocity;
    float velAlongNormal = dot(relativeVel, contact.normal);
    if (velAlongNormal > 0) return; // Separating
    
    float e = min(a.restitution, b.restitution);
    float j = -(1 + e) * velAlongNormal / (a.invMass + b.invMass);
    
    Vec3 impulse = contact.normal * j;
    a.velocity -= impulse * a.invMass;
    b.velocity += impulse * b.invMass;
}
```

## Gameplay Systems

### AI Architecture
```
Behavior Trees          State Machines          Utility AI          GOAP/HTN
├── Selector            ├── States              ├── Scorers         ├── Actions
├── Sequence            ├── Transitions         ├── Considerations  ├── Preconditions
├── Decorator           ├── Actions             ├── Response Curves ├── Effects
└── Leaf (Task)         └── Conditions          └── Weights         └── Planner
    
Best For:          Best For:              Best For:            Best For:
Complex,           Simple,                Decision-            Long-term
modular AI         reactive AI            making with        planning,
designer-friendly  few states             many factors       procedural
```

### Behavior Tree (C#)
```csharp
public abstract class BTNode {
    public enum Status { Running, Success, Failure }
    public abstract Status Tick(AIContext ctx);
}

public class Selector : BTNode {
    List<BTNode> children;
    public override Status Tick(AIContext ctx) {
        foreach (var child in children) {
            var status = child.Tick(ctx);
            if (status != Status.Failure) return status;
        }
        return Status.Failure;
    }
}

public class Sequence : BTNode {
    List<BTNode> children;
    public override Status Tick(AIContext ctx) {
        foreach (var child in children) {
            var status = child.Tick(ctx);
            if (status != Status.Success) return status;
        }
        return Status.Success;
    }
}

public class Inverter : BTNode {  // Decorator
    BTNode child;
    public override Status Tick(AIContext ctx) {
        var status = child.Tick(ctx);
        return status == Status.Success ? Status.Failure : 
               status == Status.Failure ? Status.Success : Status.Running;
    }
}

// Leaf Tasks
public class MoveToTarget : BTNode {
    public override Status Tick(AIContext ctx) {
        if (ctx.agent.MoveTowards(ctx.target, ctx.dt)) return Status.Success;
        return Status.Running;
    }
}
```

### Event System (Decoupling)
```csharp
// C# Event Bus
public static class EventBus {
    private static Dictionary<Type, List<Delegate>> subscribers = new();
    
    public static void Subscribe<T>(Action<T> handler) where T : IGameEvent {
        var type = typeof(T);
        if (!subscribers.ContainsKey(type)) subscribers[type] = new();
        subscribers[type].Add(handler);
    }
    
    public static void Unsubscribe<T>(Action<T> handler) where T : IGameEvent {
        subscribers[typeof(T)].Remove(handler);
    }
    
    public static void Publish<T>(T evt) where T : IGameEvent {
        if (subscribers.TryGetValue(typeof(T), out var list)) {
            foreach (var d in list.ToArray()) ((Action<T>)d)(evt);
        }
    }
}

// Usage
public struct PlayerDamagedEvent : IGameEvent { public int Damage; public Entity Source; }

// Publisher
EventBus.Publish(new PlayerDamagedEvent { Damage = 10, Source = enemy });

// Subscriber (in UI System)
EventBus.Subscribe<PlayerDamagedEvent>(e => ShowDamageNumber(e.Damage));
```

## Save/Load System

```csharp
// Serialization Interface
public interface ISaveable {
    string SaveId { get; }
    object CaptureState();
    void RestoreState(object state);
}

// Save Manager
public class SaveManager {
    private Dictionary<string, ISaveable> saveables = new();
    private string savePath;
    
    public void Register(ISaveable saveable) => saveables[saveable.SaveId] = saveable;
    
    public void SaveGame(int slot) {
        var data = new SaveData { slot = slot, timestamp = DateTime.Now };
        foreach (var kvp in saveables) {
            data.states[kvp.Key] = Serialize(kvp.Value.CaptureState());
        }
        File.WriteAllText(GetPath(slot), JsonSerializer.Serialize(data));
    }
    
    public void LoadGame(int slot) {
        var json = File.ReadAllText(GetPath(slot));
        var data = JsonSerializer.Deserialize<SaveData>(json);
        foreach (var kvp in data.states) {
            if (saveables.TryGetValue(kvp.Key, out var saveable)) {
                saveable.RestoreState(Deserialize(kvp.Value, saveable.GetType()));
            }
        }
    }
}
```

## Audio Architecture

```
Audio Engine
├── Mixer Groups
│   ├── Master (Volume, Limiter)
│   ├── Music (Crossfade, Ducking)
│   ├── SFX (Pitch variation, Pooling)
│   ├── Voice (Priority, Spatialization)
│   └── Ambience (Loop, Reverb)
├── Audio Sources
│   ├── 2D (UI, Music)
│   └── 3D (Spatial, Doppler, Occlusion)
├── Streaming vs Memory
├── Compression (Vorbis, ADPCM, Opus)
└── Middleware: FMOD, Wwise, Fabric, Custom
```

## Build Pipeline & CI/CD

```yaml
# .github/workflows/build.yml
name: Build
on: [push, pull_request]
jobs:
  build:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        platform: [windows, linux, macos]
        config: [Debug, Release]
    steps:
      - uses: actions/checkout@v4
      - name: Setup Unity/Unreal/Godot
      - name: Build
        run: |
          # Unity: /Applications/Unity/Hub/Editor/2022.3.x/Unity.app/Contents/MacOS/Unity -batchmode -buildTarget StandaloneOSX -executeMethod BuildScript.Build
          # Godot: godot --headless --export-release "Linux/X11" build/linux/game.x86_64
          # Unreal: RunUAT.sh BuildCookRun -project=... -platform=Linux -clientconfig=Shipping -build -cook -pak
      - name: Test
        run: ./run-tests.sh
      - name: Upload Artifacts
        uses: actions/upload-artifact@v4
        with: { name: build-${{ matrix.platform }}, path: build/ }
  
  deploy:
    needs: build
    if: github.ref == 'refs/heads/main'
    runs-on: ubuntu-latest
    steps:
      - name: Deploy to Steam
        run: steamcmd +login $STEAM_USER +run_app_build $APP_ID +quit
      - name: Deploy to itch.io
        run: butler push build/ user/game:channel
```

## Engine-Specific Guidelines

### Unity (2022.3 LTS / 6000)
- **Architecture**: ScriptableObjects for data, Addressables for assets, DOTS/ECS for performance
- **Patterns**: MonoBehaviour → ISystem (DOTS), Object Pooling, Assembly Definitions
- **Performance**: Burst Compiler, Job System, Profiler, Frame Debugger
- **Testing**: Test Runner (EditMode/PlayMode), Unity Test Framework

### Unreal Engine 5
- **Architecture**: C++ Core + Blueprints, Gameplay Ability System (GAS), Data Assets
- **Patterns**: Actor Components, Interfaces, Gameplay Tags, Gameplay Effects
- **Performance**: Niagara (VFX), Nanite (Geometry), Lumen (Lighting), Insights
- **Source Control**: Perforce (recommended), Git LFS

### Godot 4
- **Architecture**: Nodes + Scenes (Composition), GDScript/C#, Resources, Signals
- **Patterns**: Autoloads (Singletons), Scene Inheritance, Plugin System
- **Performance**: Servers (Rendering/Physics/Audio), MultiMesh, Lightmapper
- **Export**: Templates, Feature Tags, Texture Compression

### Custom Engine (C++/Rust)
- **Core**: Platform Abstraction, Memory Allocators, Asset Pipeline, Hot Reload
- **Rendering**: Render Graph, Bindless, Async Compute, Shader Compiler
- **Physics**: Jolt/PhysX/Box2D Integration, Custom Colliders
- **Scripting**: Lua (sol2), C# (.NET), Rust (wasm), Visual Scripting

## Platform Considerations

| Platform | Cert Requirements | Input | Store | Special |
|----------|-------------------|-------|-------|---------|
| **PC (Steam)** | Steamworks SDK | KB/M, Controller | Steam | Achievements, Cloud, Workshop |
| **Console (PS5/Xbox/Switch)** | TRC/XR/TCR | Controller | Proprietary | Dev Kits, NDAs, QA |
| **Mobile (iOS/Android)** | App Store/Play | Touch, Gyro | Apple/Google | IAP, Ads, 64-bit, App Thinning |
| **Web (WebGL/WASM)** | HTTPS, COOP/COEP | KB/M, Touch, Gamepad | Self/Itch | Memory limit, Threads, Audio ctx |
| **VR/AR (Quest/PSVR/Vision)** | VRC/OCR | Controllers, Hands, Eyes | Meta/Sony/Apple | 72/90/120fps, Comfort, Passthrough |

## Performance Budgets (Target 60fps = 16.67ms)

| System | Budget | Notes |
|--------|--------|-------|
| **Game Logic** | 2-4 ms | AI, Gameplay, Scripts |
| **Physics** | 2-4 ms | Collision, Integration |
| **Animation** | 1-3 ms | Skinning, Blending |
| **Culling** | 0.5-2 ms | Frustum, Occlusion |
| **Render Setup** | 1-3 ms | Draw Calls, State Changes |
| **GPU Render** | 6-10 ms | Vertices, Fragments, Post-FX |
| **Audio** | 0.5-1 ms | Mixing, DSP |
| **UI** | 1-2 ms | Layout, Rendering |
| **Total CPU** | < 12 ms | Headroom for spikes |
| **Total GPU** | < 14 ms | Varies by resolution |

## Profiling & Optimization

```cpp
// Scoped Profiler Macro
#define PROFILE_SCOPE(name) ProfileScope _profile_##__LINE__(name)

struct ProfileScope {
    const char* name;
    uint64_t start;
    ProfileScope(const char* n) : name(n), start(rdtsc()) {}
    ~ProfileScope() { Profiler::Record(name, rdtsc() - start); }
};

// Usage
void Update(float dt) {
    PROFILE_SCOPE("Update");
    PROFILE_SCOPE("Physics") { physicsSystem.Update(dt); }
    PROFILE_SCOPE("AI") { aiSystem.Update(dt); }
}
```

### Optimization Checklist
- [ ] **Algorithmic**: O(n²) → O(n log n), Spatial partitioning, Culling
- [ ] **Data**: Cache-friendly (AoS → SoA), Object pooling, Avoid allocations
- [ ] **Parallel**: Job System, Threading, GPU Compute, SIMD
- [ ] **Rendering**: Batching, Instancing, LOD, Impostors, Atlas
- [ ] **Memory**: Pool allocators, Streaming, Texture compression
- [ ] **Platform**: Burst/ISP, Console-specific, Mobile GPU (Tile-based)

## Game Design Documentation

```
GDD Structure:
1. Core Concept (Elevator Pitch, Genre, USP)
2. Gameplay Pillars (3-5 core loops)
3. Mechanics (Verbs, Rules, Systems)
4. Progression (XP, Unlocks, Difficulty Curve)
5. Economy (Resources, Sinks, Sources)
6. Level Design (Flow, Pacing, Encounters)
7. UI/UX (Wireframes, Flowcharts)
8. Art Direction (Style, Palette, References)
9. Audio Direction (Adaptive, Layers)
10. Technical (Platform, Engine, Pipeline)
11. Scope (MVP, Milestones, Risks)
12. Monetization (If applicable)
```

## Referenzen & Ressourcen

### Books
- **Game Engine Architecture** – Jason Gregory
- **Game Programming Patterns** – Robert Nystrom (http://gameprogrammingpatterns.com/)
- **Real-Time Collision Detection** – Christer Ericson
- **Mathematics for 3D Game Programming** – Eric Lengyel
- **AI for Games** – Ian Millington
- **Game Audio Programming** – Guy Somberg

### Talks & Courses
- GDC Vault: https://www.gdcvault.com/
- Handmade Hero: https://handmadehero.org/
- Stanford CS193p (iOS), CS148 (Graphics)
- Unity Learn, Unreal Academy, Godot Tutorials

### Tools
- **Profiling**: Superluminal, VTune, Instruments, Pix, RenderDoc, NSight
- **Version Control**: Git + LFS, Perforce, Plastic SCM
- **Project Mgmt**: Jira, HacknPlan, Notion, Miro
- **Art**: Aseprite, Blender, Substance, Spine, Rive
- **Audio**: Reaper, FMOD Studio, Wwise, Audacity
- **Design**: Machinations, Draw.io, Miro, Notion

### Communities
- r/gamedev, r/Unity3D, r/UnrealEngine, r/godot
- Discord: Game Dev League, Unity, Unreal, Godot, Handmade
- Forums: TIGSource, IndieDB, DevLogs