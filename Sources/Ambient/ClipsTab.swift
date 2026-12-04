import AmbientKit
import SwiftUI

// The panel's Clips tab (VX-1035, X2b; R-1035-6): save a clip of a scene to ~/Movies/Ambient — the scene,
// its length, its speed, its size and frames a second, one line saying what will be made, Save clip, then
// a progress bar with Cancel, and the saved path with Reveal in Finder. Only the face: the choices and what they make
// are AmbientKit's (ClipChoices, ClipSize, ClipJob), the helper is ClipStore's. Nothing here opens a
// system menu, a file panel or a drag: each would draw beneath the show (NoSystemWindowsOverTheShowTests),
// so the scene is a choice of in-panel buttons and every picker is segmented. Nor a hover hint, which
// draws beneath it too (VX-1043): the face already says where a clip goes and that Reveal ends the show,
// and each control's further words are its accessibility hint.

struct ClipsTab: View {
    @ObservedObject var model: PanelModel
    @ObservedObject var clips: ClipStore

    private static let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).grouping(.never)
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 3)

    var body: some View {
        let plan = model.clipPlan
        Form {
            Section {
                sceneChoice
            } header: {
                Text("Scene")
            }

            Section {
                LabeledContent("Length") {
                    HStack(spacing: 8) {
                        Picker("Length", selection: $clips.choices.seconds) {
                            ForEach(ClipChoices.lengths, id: \.self) { s in Text(ClipChoices.filmText(s)).tag(s) }
                        }
                        .labelsHidden().pickerStyle(.segmented).fixedSize()
                        TextField("Seconds", value: seconds, format: Self.number)
                            .labelsHidden().textFieldStyle(.roundedBorder).multilineTextAlignment(.trailing).frame(width: 56)
                            .accessibilityHint("Any length from 1 second to an hour")
                        Text("s").foregroundStyle(.secondary)
                    }
                }
                LabeledContent("Speed") {
                    HStack(spacing: 8) {
                        Picker("Speed", selection: speed) {
                            ForEach(SpeedSteps.steps, id: \.self) { step in Text(SpeedSteps.label(step)).tag(step) }
                        }
                        .labelsHidden().pickerStyle(.segmented).fixedSize()
                        Button("As the show") { clips.choices.speed = nil }
                            .controlSize(.small)
                            .disabled(clips.choices.speed == nil)
                            .accessibilityHint(clips.choices.speed == nil ? "The clip runs at the show's speed, \(SpeedSteps.label(model.config.speed))."
                                                             : "Back to the show's speed, \(SpeedSteps.label(model.config.speed))")
                    }
                }
                LabeledContent {
                    Picker("Size", selection: $clips.choices.size) {
                        ForEach(ClipSize.allCases, id: \.self) { size in Text(size.title).tag(size) }
                    }
                    .labelsHidden().pickerStyle(.segmented).fixedSize()
                } label: {
                    Text("Size")
                    Text("\(ShowGeometry.text(plan.movieSize)) pixels").monospacedDigit()
                }
                LabeledContent("Frames a second") {
                    Picker("Frames a second", selection: $clips.choices.fps) {
                        ForEach(ClipChoices.frameRates, id: \.self) { fps in Text("\(fps)").tag(fps) }
                    }
                    .labelsHidden().pickerStyle(.segmented).fixedSize()
                }
            } header: {
                Text("The clip")
            } footer: {
                Text(ClipChoices.summary(plan: plan, title: BrowserRules.title(model.clipScene)))
                    .font(.callout)
            }

            Section {
                saveRow(plan)
            } footer: {
                Text("A clip is the scene's own simulation at this speed, drawn offscreen with crisp pixels into an H.264 movie in ~/Movies/Ambient — no screen recording, no cursor, no dropped frames. The show goes on while it is written; closing this panel lets it finish; Esc ends the show and the clip with it. These choices last until the show ends.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: The scene: the one on screen, or any scene by name

    private var sceneChoice: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            chip("On screen: \(BrowserRules.title(model.live.now))", chosen: clips.choices.scene == nil,
                 hint: "The scene on screen when you press Save clip") { clips.choices.scene = nil }
            ForEach(model.config.playOrder, id: \.self) { name in
                chip(BrowserRules.title(name), chosen: clips.choices.scene == name,
                     hint: "A clip of \(BrowserRules.title(name))") { clips.choices.scene = name }
            }
        }
        .disabled(clips.job.isWriting)
    }

    private func chip(_ title: String, chosen: Bool, hint: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).lineLimit(1).truncationMode(.tail).frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(chosen ? .accentColor : nil)
        .foregroundStyle(chosen ? Color.primary : Color.secondary)
        .accessibilityHint(hint)
    }

    // MARK: Save, progress, the result

    @ViewBuilder private func saveRow(_ plan: ClipPlan) -> some View {
        if clips.helper == nil {
            Text("Clips are unavailable in this build: there is no clip helper beside the app (bin/ambient build or install puts one in).")
                .foregroundStyle(.secondary)
        } else if case let .writing(scene, done, total, _) = clips.job {
            HStack(spacing: 10) {
                ProgressView(value: clips.job.fraction ?? 0)
                Text("\(BrowserRules.title(scene)): \(Int((Double(done) / Double(max(1, total)) * 100).rounded(.down)))%")
                    .monospacedDigit().foregroundStyle(.secondary)
                Button("Cancel", action: clips.cancel)
                    .accessibilityHint("Stops writing; nothing is saved")
            }
        } else {
            HStack(spacing: 10) {
                Button("Save clip") { model.saveClip() }
                    .accessibilityHint("Writes \(ClipChoices.filmText(plan.seconds)) of \(BrowserRules.title(model.clipScene)) to ~/Movies/Ambient")
                result
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder private var result: some View {
        switch clips.job {
        case let .saved(path):
            Text("Saved \((path as NSString).abbreviatingWithTildeInPath)")
                .lineLimit(1).truncationMode(.middle).textSelection(.disabled)
            Button("Reveal in Finder (ends the show)", action: clips.reveal)
                .controlSize(.small)
                .accessibilityHint("Shows the file in Finder and ends the show")
        case .cancelled:
            Text("Cancelled. Nothing was saved.").foregroundStyle(.secondary)
        case let .failed(reason):
            Text("Not saved: \(reason)").foregroundStyle(.secondary).lineLimit(2)
        case .idle, .writing:
            EmptyView()
        }
    }

    // MARK: Bindings through the rules

    private var seconds: Binding<Double> {
        Binding(get: { clips.choices.seconds }, set: { clips.choices.setSeconds($0) })
    }

    private var speed: Binding<Double> {
        Binding(get: { clips.choices.speed(show: model.config.speed) },
                set: { clips.choices.setSpeed($0, show: model.config.speed) })
    }
}
