import Foundation

// The scenes, ONE PER LINE. This file merges by union (.gitattributes), so a scene branch adds exactly
// one line of the form `        Name.self,` between the markers and touches nothing else here.
public enum SceneRegistry {
    public static var all: [any AmbientScene.Type] { [
        // scenes-begin
        KoiPond.self,
        SandGarden.self,
        NightSky.self,
        LifeGarden.self,
        Murmuration.self,
        RainWindow.self,
        KoiRipplePond.self,
        CityScene.self,
        KoiColorPond.self,
        FireflyMeadow.self,
        Bonsai.self,
        JellyfishScene.self,
        SnowPines.self,
        Valley.self,
        LighthouseCoast.self,
        ShoreScene.self,
        LifeClear.self,
        Starlings.self,
        ReefScene.self,
        RomeScene.self,
        BigSur.self,
        Wildflowers.self,
        HighCountry.self,
        TeaGarden.self,
        PlanetsScene.self,
        // scenes-end
    ] }

    public static func type(named name: String) -> (any AmbientScene.Type)? {
        all.first { $0.name == name }
    }
}
