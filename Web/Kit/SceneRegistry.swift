import AmbientShim

// The web build's SceneRegistry (VX-1099): it takes the place of Sources/AmbientKit/SceneRegistry.swift in
// the staged sources, so what the module registers is exactly what it carries — the scenes of
// Sources/AmbientKit/Web/WebScenes.swift, in the web play order. Add a scene there, never here.
public enum SceneRegistry {
    /// Built once, never written (the scene types themselves are immutable).
    nonisolated(unsafe) public static let all: [any AmbientScene.Type] = WebScenes.all.map(\.type)

    public static func type(named name: String) -> (any AmbientScene.Type)? {
        all.first { $0.name == name }
    }
}
