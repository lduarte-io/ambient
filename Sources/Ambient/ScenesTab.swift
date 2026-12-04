import AmbientKit
import SwiftUI

// The panel's Scenes tab (VX-1008; notes/vx-1035-plan.md §4.1): every registered scene a row in the play
// order — handle, thumbnail, title, group, its minutes, its switch, Play, Next and its menu — with group
// chips above and, below, what is true now and the two choices. Only the face: what each control does
// is PanelModel's binding to BrowserRules, and the host carries out the moves.
//
// The list is a plain scroll view of rows one pitch tall — but the row whose caption is open, which is
// taller (CaptionFold) — never a List with `onMove`: nothing here starts a system drag, whose image the
// window server draws beneath the show (the live look's V1-1). A row is re-ordered inside the panel
// instead — PanelReorder.swift.
//
// No hover hints (VX-1043: a system tooltip draws beneath the show). Two things only a hint said are on
// the face: under a group chip, why there is no handle; and, below the choices, what a double-click on a
// picture does. Every hint's words stay on their control as its accessibility hint.

struct ScenesTab: View {
    @ObservedObject var model: PanelModel

    var body: some View {
        VStack(spacing: 0) {
            chips
                .padding(.horizontal, 16).padding(.vertical, 10)
            Divider()
            sceneList
            Divider()
            footer
                .padding(.horizontal, 16).padding(.vertical, 10)
        }
    }

    // MARK: The list

    private var sceneList: some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                ForEach(Array(model.rows.enumerated()), id: \.element) { index, name in
                    let lifted = model.lift?.name == name
                    let unfolded = model.captions.open == name
                    // One pitch tall, but the row whose caption is open grows to fit it (CaptionFold); its
                    // height as drawn is what a right-click's row, the menu's place and a moved row's scroll
                    // read (ListPitch). A lift reads the pitch alone (RowLift): a row dragged past an open
                    // caption is drawn up to its extra height off the gap it lands in (PROVISIONAL).
                    SceneRow(model: model, name: name, captionOpen: unfolded)
                        .frame(height: unfolded ? nil : CGFloat(model.rowHeight))
                        .frame(minHeight: model.rowHeight)
                        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: {
                            model.captionMeasured(name, height: $0)
                        }
                        .offset(y: model.lift?.offset(ofRow: index) ?? 0)
                        .zIndex(lifted ? 1 : 0)
                        // The rows standing aside slide; the lifted one follows the pointer as it is.
                        .animation(lifted ? nil : .easeOut(duration: 0.15), value: model.lift?.landing)
                }
            }
            .padding(.horizontal, 8)
        }
        .scrollPosition($model.scrollPosition)
        .onScrollGeometryChange(for: PanelModel.ListScroll.self) { g in
            PanelModel.ListScroll(offset: g.contentOffset.y + g.contentInsets.top, content: g.contentSize.height,
                                  viewport: g.containerSize.height)
        } action: { _, now in
            model.scrolled(now)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { model.listFrame = $0 }
        .overlay(alignment: .topLeading) { menuOverlay }
    }

    /// The open row menu, drawn inside the panel (a system menu would open at layer 101, beneath the
    /// show): a card by its row, over a catcher that closes it at a click anywhere else in the list.
    @ViewBuilder private var menuOverlay: some View {
        if let name = model.menuRow, let index = model.rows.firstIndex(of: name) {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .onTapGesture { model.closeMenu() }
                    RowMenu(model: model, name: name)
                        .offset(x: max(4, geo.size.width - RowMenu.width - 12),
                                y: BrowserRules.menuTop(rowTop: model.pitch.top(ofRow: index) - model.scroll.offset,
                                                        rowHeight: model.pitch.height(ofRow: index),
                                                        menuHeight: RowMenu.height, listHeight: geo.size.height))
                }
            }
        }
    }

    // MARK: Chips

    private var chips: some View {
        HStack(spacing: 6) {
            chip("All", nil)
            ForEach(SceneGroup.allCases, id: \.self) { group in chip(group.title, group) }
            // Under a chip the handles and menus are gone (a filtered list cannot say where a row lands).
            if model.filter != nil {
                Text("To change the order, go back to All.")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    .padding(.leading, 4)
            }
            Spacer(minLength: 12)
            Button {
                model.resetOrder()
            } label: {
                Label("Reset order", systemImage: "arrow.counterclockwise")
            }
            .controlSize(.small)
            .disabled(!model.hasOwnOrder)
            .accessibilityHint(model.hasOwnOrder ? "Back to the default order, grouped." : "The scenes are in the default order.")
        }
    }

    private func chip(_ title: String, _ group: SceneGroup?) -> some View {
        let chosen = model.filter == group
        return Button(title) { model.filter = group }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .tint(chosen ? .accentColor : nil)
            .foregroundStyle(chosen ? Color.primary : Color.secondary)
            .accessibilityHint(group == nil ? "Every scene. Drag a row by its handle, or use its … menu, to change the order." : "Only \(title). To change the order, go back to All.")
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Now:").foregroundStyle(.secondary)
                Text(BrowserRules.title(model.live.now))
                Text("·").foregroundStyle(.tertiary)
                Text("Up next:").foregroundStyle(.secondary)
                Text(BrowserRules.title(model.live.upNext))
                if !model.live.queue.isEmpty {
                    Text("·").foregroundStyle(.tertiary)
                    Text("Queued:").foregroundStyle(.secondary)
                    ForEach(model.live.queue, id: \.self) { name in
                        HStack(spacing: 2) {
                            Text(BrowserRules.title(name))
                            Button {
                                model.onUnqueue(name)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .accessibilityHint("Take \(BrowserRules.title(name)) out of the queue")
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            Picker("When a scene's minutes are up:", selection: model.movesOn) {
                Text("go to the next").tag(true)
                Text("stay until Space").tag(false)
            }
            .pickerStyle(.radioGroup)
            .horizontalRadioGroupLayout()
            Picker("Order:", selection: model.shuffled) {
                Text("in this order").tag(false)
                Text("shuffled").tag(true)
            }
            .pickerStyle(.radioGroup)
            .horizontalRadioGroupLayout()
            Text("Double-click a picture to play its scene and close this panel.")
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .font(.callout)
    }
}
