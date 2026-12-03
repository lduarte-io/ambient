import AmbientKit
import SwiftUI

// The panel's Settings tab: what the settings pane held (timing, picture, weather) and the speed
// (notes/vx-1035-plan.md §4.1). Every change applies at once and is saved to her config, which holds
// only what differs from the defaults (R-997-9); the weather choices go to their own file beside it.
// Only the face: what each control may do is AmbientKit's (PaneRules, LiveSettings, WeatherRule).

struct SettingsTab: View {
    @ObservedObject var model: PanelModel
    /// The field as she types it; it becomes her spot when she presses Return or leaves the field.
    @State private var place = ""
    @FocusState private var placeFocused: Bool

    private static let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).grouping(.never)

    var body: some View {
        Form {
            Section {
                LabeledContent("Usual minutes on screen") {
                    numberField("Usual minutes on screen", model.defaultMinutes, in: 0...AmbientConfig.longestMinutes, step: 1)
                }
                LabeledContent("Dissolve, in seconds") {
                    numberField("Dissolve, in seconds", model.dissolveSeconds, in: 0...30, step: 0.5)
                }
            } header: {
                Text("Timing")
            } footer: {
                Text("0 minutes keeps a scene on screen until you press Space. A scene's own minutes are on the Scenes tab.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Speed") {
                    HStack(spacing: 8) {
                        Picker("Speed", selection: model.speed) {
                            ForEach(SpeedSteps.steps, id: \.self) { step in
                                Text(SpeedSteps.label(step)).tag(step)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .fixedSize()
                        Button("1×", action: model.useNormalSpeed)
                            .controlSize(.small)
                            .disabled(model.speedIsNormal)
                            .accessibilityHint(model.speedIsNormal ? "This is the default." : "Back to the default, 1×")
                    }
                }
            } header: {
                Text("Speed")
            } footer: {
                Text("Speeds up the scenes' own time (a year in the seasons scenes, a day in the others). Minutes on screen stay real minutes. ↑ and ↓ change it during the show, and 1 puts it back.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Frame rate") {
                    HStack(spacing: 8) {
                        Text("\(model.config.fps, format: Self.number) fps").monospacedDigit()
                        Stepper("Frame rate", value: model.frameRate, in: AmbientConfig.paneFrameRates, step: 1)
                            .labelsHidden()
                        defaultButton(model.frameRateIsDefault, model.useDefaultFrameRate,
                                      hint: "Back to the default, \(model.defaults.fps.formatted(Self.number)) fps")
                    }
                }
                LabeledContent {
                    HStack(spacing: 8) {
                        Text(Self.points(model.config.pixelScale)).monospacedDigit()
                        Stepper("Pixel size", value: model.pixelScale, in: AmbientConfig.panePixelScales, step: 1)
                            .labelsHidden()
                        defaultButton(model.pixelScaleIsDefault, model.useDefaultPixelScale,
                                      hint: "Back to the default, \(Self.points(model.defaults.pixelScale))")
                    }
                } label: {
                    Text("Pixel size")
                    Text("The picture is \(model.sceneSizeText(pixelScale: model.config.pixelScale)) pixels")
                }
            } header: {
                Text("Picture")
            } footer: {
                Text("Bigger pixels make a chunkier picture that is lighter to draw. A new pixel size starts the scene afresh.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Show the temperature outside", isOn: $model.weather.enabled)
                TextField("Latitude, longitude", text: $place, prompt: Text("40.7, -74.0"))
                    .focused($placeFocused)
                    .onSubmit(commitPlace)
                Picker("Units", selection: $model.weather.unit) {
                    Text("°F").tag(TemperatureUnit.fahrenheit)
                    Text("°C").tag(TemperatureUnit.celsius)
                }
                .pickerStyle(.segmented)
                Text(model.weatherStatus)
                    .font(.callout).foregroundStyle(.secondary)
            } header: {
                Text("Weather")
            } footer: {
                Text("Off unless you turn it on. When it's on, Ambient asks Open-Meteo for the temperature at this latitude and longitude, rounded to one decimal (about ten kilometres), at most every fifteen minutes. The request says nothing else about you or this Mac: no place name, not your unit, not your language. Like any request, it comes from your internet address. Scenes that show the weather use it.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
            } footer: {
                Text("Anything you leave alone keeps following the defaults. Esc closes this panel, and Esc again ends the show. While this panel has the keyboard, the keys are its own; the show's keys work when the picture has it (close the panel, or click the picture).")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { place = model.weather.place }
        .onChange(of: placeFocused) { _, focused in if !focused { commitPlace() } }
        .onChange(of: model.weather.enabled) { _, _ in commitPlace() }
        .onDisappear(perform: commitPlace)
    }

    /// "3 points" (a pixel's side on screen).
    private static func points(_ scale: Double) -> String {
        "\(scale.formatted(number)) \(scale == 1 ? "point" : "points")"
    }

    /// Back to the default; greyed while the value already is the default. Its words for VoiceOver are its
    /// accessibility hint (no hover hints: a tooltip draws beneath the show, VX-1043).
    private func defaultButton(_ isDefault: Bool, _ action: @escaping () -> Void, hint: String) -> some View {
        Button("Default", action: action)
            .controlSize(.small)
            .disabled(isDefault)
            .accessibilityHint(isDefault ? "This is the default." : hint)
    }

    private func numberField(_ label: String, _ value: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        HStack(spacing: 6) {
            TextField(label, value: value, format: Self.number)
                .labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 52)
            Stepper(label, value: value, in: range, step: step).labelsHidden()
        }
    }

    /// The place is taken when she finishes typing it (Return, leaving the field, turning weather on,
    /// closing the panel), never per letter; the field then shows the spot as it is used.
    private func commitPlace() {
        model.weather.setPlace(place)
        if place != model.weather.place { place = model.weather.place }
    }
}
