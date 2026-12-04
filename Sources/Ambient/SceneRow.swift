import AmbientKit
import SwiftUI

// One scene's row in the Scenes tab, and its menu. The handle lifts the row inside the panel (a press and
// moves, nothing that needs force, hover or a long press — so a scripted drag works as a hand's does; the
// press is followed by AppKit, keys included, RowHandle.swift); the "…" button opens the row's menu, drawn
// inside the panel. Both only under All. The rest — thumbnail, minutes, switch, Play, Next — is as it
// was. PanelReorder.swift says what each does.
//
// No hover hints (VX-1043): a system tooltip draws beneath the show, so none is ever seen. What a hint
// said that the face did not — what the scene is — is the row's caption, and the tab says what a
// double-click on a picture does; each hint's words stay on their control as its accessibility hint, for
// VoiceOver. The caption is cut at two lines; a click on it shows the whole of it, the row growing to fit,
// and does nothing else (CaptionFold; CaptionClick.swift takes the click).

struct SceneRow: View {
    @ObservedObject var model: PanelModel
    let name: String
    /// Its caption unfolded: shown whole, the row as tall as it needs.
    var captionOpen = false

    private static let number = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1)).grouping(.never)

    var body: some View {
        let on = model.config.isOn(name)
        let title = BrowserRules.title(name)
        let isNow = model.live.now == name
        let place = model.queuePlace(name)
        let lifted = model.lift?.name == name
        HStack(alignment: .center, spacing: 10) {
            handle(title)
            ThumbnailView(store: model.thumbnails, name: name)
                .opacity(on ? 1 : 0.45)
                .onTapGesture(count: 2) { model.onPlayAndClose(name) }
                .accessibilityHint("Double-click to play \(title) and close this panel")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    if isNow {
                        Image(systemName: "play.fill").font(.caption2).foregroundStyle(Color.accentColor)
                    }
                    Text(title).fontWeight(isNow ? .semibold : .regular).lineLimit(1)
                }
                // Its group and what it is (BrowserRules.caption): two quiet lines at most, in the row's
                // own height — or, unfolded by a click on it, the whole of it.
                Text(BrowserRules.caption(name)).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(captionOpen ? nil : 2).truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: captionOpen)
                    .overlay { CaptionClick(model: model, name: name) }
            }
            .foregroundStyle(on ? Color.primary : Color.secondary)
            Spacer(minLength: 8)
            TextField("Minutes on screen for \(title)", value: model.minutes(name), format: Self.number,
                      prompt: Text(model.config.rotateMinutes.formatted(Self.number)))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.trailing)
                .frame(width: 44)
                .disabled(!on)
                .accessibilityHint("Minutes on screen for \(title). Leave it empty for the usual time.")
            Text("min").foregroundStyle(.secondary)
            Toggle("Show \(title)", isOn: model.isOn(name))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .disabled(model.isLastOn(name))
                .accessibilityHint(model.isLastOn(name) ? "One scene always stays on." : on ? "Turn \(title) off" : "Turn \(title) on")
            Button("Play") { model.onPlay(name) }
                .controlSize(.small)
                .accessibilityHint("Play \(title) now")
            Button {
                model.onNext(name)
            } label: {
                Text(place.map { "Queued \($0)" } ?? "Next").frame(minWidth: 58)
            }
            .controlSize(.small)
            .tint(place == nil ? nil : .accentColor)
            .buttonStyle(.bordered)
            .accessibilityHint(place == nil ? "Play \(title) after the scene on screen" : "\(title) is number \(place ?? 0) in the queue. Press again to take it out.")
            Button {
                model.toggleMenu(name)
            } label: {
                Image(systemName: "ellipsis").frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .opacity(model.canReorder ? 1 : 0)
            .disabled(!model.canReorder)
            .accessibilityHint("Move \(title): to the top, up, down or to the bottom")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, captionOpen ? 6 : 0) // grown, it keeps the room a still keeps above and below
        .frame(maxHeight: .infinity)
        .background { background(isNow: isNow, lifted: lifted, selected: model.selected == name) }
        .scaleEffect(lifted ? 1.012 : 1)
        .contentShape(Rectangle())
        // A click anywhere on the row makes it the one ⌥↑ ⌥↓ move (alongside whatever was clicked).
        .simultaneousGesture(TapGesture().onEnded { model.select(name) })
    }

    /// The handle: press and move to lift the row (only under All; hidden under a group chip). The glyph is
    /// SwiftUI's; the press is AppKit's, over it (RowHandle: the drags, the release and the key-downs read
    /// from the app's own queue while the button is down — VX-1042).
    private func handle(_ title: String) -> some View {
        Image(systemName: "line.3.horizontal")
            .foregroundStyle(model.lift?.name == name ? .secondary : .tertiary)
            .frame(width: 22)
            .frame(maxHeight: .infinity)
            .overlay { RowHandle(model: model, name: name, enabled: model.canReorder) }
            .opacity(model.canReorder ? 1 : 0)
            .allowsHitTesting(model.canReorder)
            .accessibilityHint("Drag to move \(title) in the order (Esc puts it back)")
    }

    /// The scene on screen tinted; the selected row outlined; a lifted row solid, with a soft shadow, so
    /// it reads above the rows it passes.
    private func background(isNow: Bool, lifted: Bool, selected: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        return ZStack {
            shape.fill(lifted ? Color(nsColor: .windowBackgroundColor) : .clear)
                .shadow(color: .black.opacity(lifted ? 0.55 : 0), radius: lifted ? 9 : 0, y: lifted ? 4 : 0)
            shape.fill(isNow ? Color.accentColor.opacity(0.16) : .clear)
            shape.strokeBorder(selected ? Color.accentColor.opacity(0.65) : .clear, lineWidth: 1.5)
        }
    }
}

/// A row's menu: Move to top, Move up, Move down, Move to bottom, each greyed where it cannot apply.
/// Drawn inside the panel — a system menu's window opens at layer 101, beneath the show — and closed by
/// a choice, Esc, a click elsewhere in the list, or scrolling.
struct RowMenu: View {
    @ObservedObject var model: PanelModel
    let name: String

    static let width = 176.0
    static let itemHeight = 24.0
    static let inset = 5.0
    static var height: Double { Double(BrowserRules.RowMove.allCases.count) * itemHeight + inset * 2 }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(BrowserRules.RowMove.allCases, id: \.self) { move in
                RowMenuItem(title: move.title, symbol: Self.symbol(move), enabled: model.canMove(name, move)) {
                    model.move(name, move)
                }
            }
        }
        .padding(Self.inset)
        .frame(width: Self.width, height: Self.height)
        .background {
            RoundedRectangle(cornerRadius: 7)
                .fill(Color(nsColor: .windowBackgroundColor))
                .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
        }
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.12)))
    }

    static func symbol(_ move: BrowserRules.RowMove) -> String {
        switch move {
        case .toTop: "arrow.up.to.line"
        case .up: "arrow.up"
        case .down: "arrow.down"
        case .toBottom: "arrow.down.to.line"
        }
    }
}

private struct RowMenuItem: View {
    let title: String
    let symbol: String
    let enabled: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let lit = hovering && enabled
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 16)
                Text(title)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: RowMenu.itemHeight)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 4).fill(lit ? Color.accentColor : .clear))
            .foregroundStyle(lit ? Color.white : enabled ? Color.primary : Color.secondary.opacity(0.6))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .onHover { hovering = $0 }
    }
}
