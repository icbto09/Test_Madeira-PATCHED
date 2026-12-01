import Foundation
import SwiftUI
import UIKit

/// Gesture zones: invisible rectangles on screen where a gesture becomes input.
///
/// - A stick zone is a floating stick: the finger's landing point is the center,
///   and dragging from it deflects a controller stick (LS/RS) or a key stick
///   (WASD/arrows).
///
/// - A swipe zone turns a swipe into a short press of one input per direction
///   (D-pad by default), optionally limited to horizontal or vertical swipes,
///   and a tap into another.
///
/// - A look zone moves the mouse by the finger's motion, like a trackpad.
///
/// Zones sit under the touch controls: a control drawn over a zone keeps its
/// touches. They are edited in the controls editor, with the zone button.
// GestureZoneKind, SwipeDirections and GestureZone live in TouchControlPresets.swift's
// pure section: layouts store zones, and the host test compiles that section alone.

final class GestureZonesModel: ObservableObject {
    static let shared = GestureZonesModel()
    static let enabled = GamepadInput.flag("MADEIRA_GESTURE_ZONES")

    /// Saved once edits pause: a drag changes the zones every frame, and a file
    /// write per frame made moving a box lag.
    @Published var zones: [GestureZone] = [] { didSet { scheduleSave() } }
    /// The zones that feed the controller; the overlay reconfigures the pad
    /// only when this changes, not on every move.
    var padZoneIDs: Set<UUID> { Set(zones.filter(\.feedsPad).map(\.id)) }
    private var saveWork: DispatchWorkItem?
    private func scheduleSave() {
        guard !loading else { return }
        saveWork?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.save() }
        saveWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: w)
    }
    @Published var selected: UUID?

    private var loading = false
    private static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("madeira-gesture-zones.json")
    }
    private init() {
        loading = true
        if let d = try? Data(contentsOf: Self.url),
           let z = try? JSONDecoder().decode([GestureZone].self, from: d) { zones = z }
        loading = false
    }
    private func save() {
        guard !loading, let d = try? JSONEncoder().encode(zones) else { return }
        try? d.write(to: Self.url, options: .atomic)
    }

    func index(of id: UUID?) -> Int? { id.flatMap { id in zones.firstIndex { $0.id == id } } }
    func contains(_ p: CGPoint, in bounds: CGRect) -> Bool {
        Self.enabled && zones.contains { $0.contains(p, in: bounds.size) }
    }
    /// Pinch in the editor: scales the selected zone about its centre.
    private var pinchBase: GestureZone?
    func pinch(_ factor: Double?) {
        guard let i = index(of: selected), zones[i].locked != true else { return }
        guard let f = factor else { pinchBase = nil; return }
        if pinchBase == nil { pinchBase = zones[i] }
        guard let b = pinchBase else { return }
        let w = min(max(b.w * f, 0.06), 1), h = min(max(b.h * f, 0.08), 1)
        zones[i].w = w; zones[i].h = h
        zones[i].x = min(max(b.x + (b.w - w) / 2, 0), 1 - w)
        zones[i].y = min(max(b.y + (b.h - h) / 2, 0), 1 - h)
    }
    func add() {
        var z = GestureZone()
        // A second zone defaults to the right half, as a look or right stick area.
        if zones.contains(where: { $0.x < 0.5 }) { z.x = 0.6; z.stick = .pad("RS") }
        zones.append(z)
        selected = z.id
    }
}

// MARK: - Touch handling

struct GestureZoneSurface: UIViewRepresentable {
    let zone: GestureZone
    func makeUIView(context: Context) -> GestureZoneView { GestureZoneView() }
    func updateUIView(_ view: GestureZoneView, context: Context) { view.configure(zone) }
    static func dismantleUIView(_ view: GestureZoneView, coordinator: ()) { view.releaseAll() }
}

final class GestureZoneView: UIView {
    private struct Finger {
        var owner = UUID()
        var origin: CGPoint
        var last: CGPoint
        var began: TimeInterval
        var swiped = false
        var stickDir = -1
        var thresholdOn = false
        var thresholdOwner = UUID()   // its own pad hold, so it does not replace the stick's
    }
    private var fingers: [ObjectIdentifier: Finger] = [:]
    /// The one finger that drives a stick or look zone; later fingers are ignored.
    private var driver: ObjectIdentifier?
    private var zone = GestureZone()
    private var carryX = 0.0, carryY = 0.0

    init() {
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        NotificationCenter.default.addObserver(self, selector: #selector(interrupted),
            name: UIApplication.willResignActiveNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    deinit { NotificationCenter.default.removeObserver(self); stickTimer?.invalidate() }

    func configure(_ z: GestureZone) {
        if z.kind != zone.kind || z.stick != zone.stick || z.mouseStick != zone.mouseStick || z.thresholdAction != zone.thresholdAction { releaseAll() }
        zone = z
    }
    override func didMoveToWindow() { super.didMoveToWindow(); if window == nil { releaseAll() } }
    @objc private func interrupted() { releaseAll() }

    func releaseAll() {
        for f in fingers.values { release(f) }
        fingers.removeAll()
        driver = nil
        stopMouseStick()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            let key = ObjectIdentifier(t)
            fingers[key] = Finger(origin: p, last: p, began: t.timestamp)
            if zone.kind != .swipe, driver == nil { driver = key }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard UIApplication.shared.applicationState == .active else { releaseAll(); return }
        for t in touches {
            let key = ObjectIdentifier(t)
            guard var f = fingers[key] else { continue }
            let p = t.location(in: self)
            switch zone.kind {
            case .stick where key == driver: moveStick(&f, p)
            case .look where key == driver: look(&f, p)
            case .swipe: swipe(&f, p)
            default: break
            }
            f.last = p
            fingers[key] = f
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, tapAllowed: true) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches, tapAllowed: false) }

    private func finish(_ touches: Set<UITouch>, tapAllowed: Bool) {
        for t in touches {
            let key = ObjectIdentifier(t)
            guard let f = fingers.removeValue(forKey: key) else { continue }
            if zone.kind == .swipe, tapAllowed, !f.swiped,
               hypot(f.last.x - f.origin.x, f.last.y - f.origin.y) < 12, t.timestamp - f.began < 0.3 {
                pulse(zone.tap)
            }
            release(f)
            if key == driver { driver = nil; carryX = 0; carryY = 0; stopMouseStick() }
        }
    }

    private func release(_ f: Finger) {
        if zone.kind == .stick, zone.mouseStick != true {
            if zone.stick.isPad { GamepadInput.shared.touch(owner: f.owner, control: zone.id, value: nil) }
            if let q = zone.stick.stickKeys { for vk in PadKeyboardMouse.sectorKeys(f.stickDir, q) { winios_post_key(vk, 0) } }
        }
        if zone.kind == .stick, f.thresholdOn, let a = zone.thresholdAction { holdThreshold(a, f, down: false) }
    }

    // ---- stick ----

    private func moveStick(_ f: inout Finger, _ p: CGPoint) {
        let radius = 70 / max(0.25, zone.sensitivity)
        let x = Double(p.x - f.origin.x) / radius, y = Double(f.origin.y - p.y) / radius
        updateThreshold(&f, hypot(x, y))
        if zone.mouseStick == true {
            if Self.mouseStickEnabled { startMouseStick(x, y) }
        } else if let name = zone.stick.padName {
            GamepadInput.shared.touch(owner: f.owner, control: zone.id,
                                      value: TouchPadAction.sample(name, x: x, y: y))
        } else if let q = zone.stick.stickKeys {
            let next = PadKeyboardMouse.sector(min(1, x), min(1, y))
            guard next != f.stickDir else { return }
            let old = Set(PadKeyboardMouse.sectorKeys(f.stickDir, q)), new = Set(PadKeyboardMouse.sectorKeys(next, q))
            for vk in old.subtracting(new) { winios_post_key(vk, 0) }
            for vk in new.subtracting(old) { winios_post_key(vk, 1) }
            f.stickDir = next
        }
    }

    // ---- threshold action ----
    // Past `thresholdAt` of full push the zone also holds one more action; it lets go
    // 0.05 below that, so a thumb resting on the edge does not flicker it.

    /// env.MADEIRA_STICK_THRESHOLD = 0: no threshold action is offered or sent.
    static var thresholdEnabled: Bool { MadeiraConfig.flag("MADEIRA_STICK_THRESHOLD") }

    private func updateThreshold(_ f: inout Finger, _ deflection: Double) {
        guard Self.thresholdEnabled, let a = zone.thresholdAction, a != .none else { return }
        let at = min(1, max(0.5, zone.thresholdAt ?? 0.9))
        if !f.thresholdOn, deflection >= at {
            f.thresholdOn = true; holdThreshold(a, f, down: true)
            LogStore.shared.log("[ctl-threshold] on action=\(GestureZonePanel.name(a)) at=\(at)")
        } else if f.thresholdOn, deflection < at - 0.05 {
            f.thresholdOn = false; holdThreshold(a, f, down: false)
            LogStore.shared.log("[ctl-threshold] off action=\(GestureZonePanel.name(a))")
        }
    }

    /// Presses or releases `a` the way a held button would. Scroll and the keyboard toggle
    /// have no held state: they fire once when the stick crosses the point.
    private func holdThreshold(_ a: ControlAction, _ f: Finger, down: Bool) {
        switch a {
        case .pad(let name):
            // The zone's id is the control the pad surface allows; the owner is separate from the stick's.
            GamepadInput.shared.touch(owner: f.thresholdOwner, control: zone.id,
                                      value: down ? TouchPadAction.sample(name) : nil)
        case .key(let vk): winios_post_key(vk, down ? 1 : 0)
        case .mouseLeft:   winios_pointer(0, 0, MouseTuning.current.swapped(down ? 0x0002 : 0x0004), 0)
        case .mouseRight:  winios_pointer(0, 0, MouseTuning.current.swapped(down ? 0x0008 : 0x0010), 0)
        case .mouseMiddle: winios_pointer(0, 0, down ? 0x0020 : 0x0040, 0)
        case .scrollUp, .scrollDown, .keyboardToggle: if down { pulse(a) }
        case .none, .joystickWASD, .joystickArrows: break
        }
    }

    // ---- mouse stick ----
    // The stick moves the mouse for as long as it is held off centre: speed follows
    // how far it is pushed. A timer keeps it going while the finger rests.

    /// env.MADEIRA_MOUSE_STICK = 0: a Mouse stick zone sends nothing and the Output menu
    /// does not offer Mouse.
    static var mouseStickEnabled: Bool { MadeiraConfig.flag("MADEIRA_MOUSE_STICK") }
    /// Mouse counts per second at full deflection and speed 1.
    private static let mouseStickRate = 900.0
    private static let deadZone = 0.12
    private var stickVec = (x: 0.0, y: 0.0)
    private var stickTimer: Timer?
    private var stickTime = 0.0
    /// MouseTuning read once per touch, not 120 times a second (it reads the environment).
    private var stickTuning = MouseTuning()

    private func startMouseStick(_ x: Double, _ y: Double) {
        let m = hypot(x, y)
        if m <= Self.deadZone { stickVec = (0, 0) }
        else {
            // Rescale past the dead zone, cap at full, and ease the low end for fine aim.
            let t = min(1, (m - Self.deadZone) / (1 - Self.deadZone))
            let k = t * t / m
            stickVec = (x * k, y * k)
        }
        guard stickTimer == nil else { return }
        stickTuning = MouseTuning.current
        LogStore.shared.log("[ctl-mouse-stick] on speed=\(zone.mouseStickSpeed ?? 1) stickSpeed=\(stickTuning.stickSpeed)")
        stickTime = ProcessInfo.processInfo.systemUptime
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.mouseStickTick() }
        RunLoop.main.add(timer, forMode: .common)
        stickTimer = timer
    }

    private func mouseStickTick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.05, now - stickTime); stickTime = now
        guard stickVec.x != 0 || stickVec.y != 0 else { return }
        let tuning = stickTuning
        let gain = Self.mouseStickRate * (zone.mouseStickSpeed ?? 1) * tuning.stickSpeed * dt
        let xSign = zone.mouseInvertX == true ? -1.0 : 1.0
        let ySign = (zone.mouseInvertY ?? tuning.invertY) ? -1.0 : 1.0
        carryX += stickVec.x * gain * xSign
        carryY -= stickVec.y * gain * ySign   // stick up is positive; screen down is positive
        let dx = carryX.rounded(.towardZero), dy = carryY.rounded(.towardZero)
        carryX -= dx; carryY -= dy
        if dx != 0 || dy != 0 { HardwareInput.shared.postRelative(Int32(dx), Int32(dy)) }
    }

    private func stopMouseStick() {
        if stickTimer != nil { LogStore.shared.log("[ctl-mouse-stick] off") }
        stickTimer?.invalidate(); stickTimer = nil
        stickVec = (0, 0)
        carryX = 0; carryY = 0
    }

    // ---- look ----

    private func look(_ f: inout Finger, _ p: CGPoint) {
        let tuning = MouseTuning.current
        carryX += Double(p.x - f.last.x) * 2 * zone.sensitivity * tuning.speed
        carryY += Double(p.y - f.last.y) * 2 * zone.sensitivity * tuning.speed * tuning.yFactor
        let dx = carryX.rounded(.towardZero), dy = carryY.rounded(.towardZero)
        carryX -= dx; carryY -= dy
        if dx != 0 || dy != 0 { HardwareInput.shared.postRelative(Int32(dx), Int32(dy)) }
    }

    // ---- swipe ----

    /// A swipe fires once its length passes the threshold, then measures again
    /// from where it fired, so one long stroke or a back-and-forth repeats.
    private func swipe(_ f: inout Finger, _ p: CGPoint) {
        let threshold = 36 / max(0.25, zone.sensitivity)
        let dx = p.x - f.origin.x, dy = p.y - f.origin.y
        let dir: String?
        switch zone.directions {
        case .horizontal: dir = abs(dx) >= threshold ? (dx > 0 ? "right" : "left") : nil
        case .vertical:   dir = abs(dy) >= threshold ? (dy > 0 ? "down" : "up") : nil
        case .four:
            if hypot(dx, dy) < threshold { dir = nil }
            else if abs(dx) > abs(dy) { dir = dx > 0 ? "right" : "left" }
            else { dir = dy > 0 ? "down" : "up" }
        }
        guard let dir else { return }
        f.swiped = true
        f.origin = p
        pulse(zone.swipe[dir] ?? .none)
    }

    /// A short press: long enough for a game polling at 30 Hz to see it.
    private func pulse(_ action: ControlAction) {
        let hold = 0.07
        switch action {
        case .pad(let name):
            let owner = UUID(), control = zone.id
            GamepadInput.shared.touch(owner: owner, control: control, value: TouchPadAction.sample(name))
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                GamepadInput.shared.touch(owner: owner, control: control, value: nil)
            }
        case .key(let vk):
            winios_post_key(vk, 1)
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { winios_post_key(vk, 0) }
        case .mouseLeft, .mouseRight:
            let tuning = MouseTuning.current
            let down = tuning.swapped(action == .mouseLeft ? 0x0002 : 0x0008), up = tuning.swapped(action == .mouseLeft ? 0x0004 : 0x0010)
            winios_pointer(0, 0, down, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { winios_pointer(0, 0, up, 0) }
        case .mouseMiddle:
            winios_pointer(0, 0, 0x0020, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) { winios_pointer(0, 0, 0x0040, 0) }
        case .scrollUp, .scrollDown:
            winios_pointer(0, 0, 0x0800, action.wheelDelta)
        case .keyboardToggle:
            MetalBackedView.toggleKeyboard()
        case .none, .joystickWASD, .joystickArrows:
            break
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

// MARK: - Views

/// The zones layer, under the touch controls. In play the zones are invisible
/// touch surfaces; in the editor they are outlined boxes to drag and resize.
struct GestureZonesLayer: View {
    let screen: CGSize
    let editing: Bool
    @ObservedObject private var z = GestureZonesModel.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(z.zones) { zone in
                let r = zone.rect(in: screen)
                Group {
                    if editing { GestureZoneEditBox(zone: zone, screen: screen) }
                    else { GestureZoneSurface(zone: zone) }
                }
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
            }
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }
}

private struct GestureZoneEditBox: View {
    let zone: GestureZone
    let screen: CGSize
    @ObservedObject private var z = GestureZonesModel.shared
    @State private var base: GestureZone?

    private var selected: Bool { z.selected == zone.id }
    private var outline: RoundedRectangle { RoundedRectangle(cornerRadius: 12) }

    /// Which edges a handle moves: -1 the left/top edge, 1 the right/bottom edge, 0 neither.
    private static let handles: [(x: Int, y: Int)] = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]

    var body: some View {
        GeometryReader { g in
            ZStack {
                outline
                    .fill(Color.cyan.opacity(selected ? 0.18 : 0.08))
                    .overlay(outline.stroke(Color.cyan.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
                    .overlay(Text(caption).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white))
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .onChanged { v in edit { b, i in
                            z.zones[i].x = min(max(b.x + v.translation.width / screen.width, 0), 1 - b.w)
                            z.zones[i].y = min(max(b.y + v.translation.height / screen.height, 0), 1 - b.h)
                        } }
                        .onEnded { _ in base = nil })
                if zone.locked == true {
                    Image(systemName: "lock.fill").font(.system(size: 13)).foregroundStyle(.white.opacity(0.8))
                        .position(x: g.size.width - 16, y: 16)
                } else if selected {
                    ForEach(0..<Self.handles.count, id: \.self) { k in
                        handle(Self.handles[k], in: g.size)
                    }
                }
            }
        }
    }

    private func handle(_ h: (x: Int, y: Int), in size: CGSize) -> some View {
        Circle().fill(Color.white).frame(width: 18, height: 18)
            .overlay(Circle().stroke(Color.cyan, lineWidth: 3))
            .frame(width: 44, height: 44)          // a finger-sized target around the dot
            .contentShape(Rectangle())
            .position(x: size.width / 2 * CGFloat(1 + h.x), y: size.height / 2 * CGFloat(1 + h.y))
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .onChanged { v in edit { b, i in
                    let dx = v.translation.width / screen.width, dy = v.translation.height / screen.height
                    let minW = 0.06, minH = 0.08
                    var x = b.x, y = b.y, w = b.w, hh = b.h
                    if h.x == -1 { let nx = min(max(b.x + dx, 0), b.x + b.w - minW); w = b.w + (b.x - nx); x = nx }
                    if h.x == 1 { w = min(max(b.w + dx, minW), 1 - b.x) }
                    if h.y == -1 { let ny = min(max(b.y + dy, 0), b.y + b.h - minH); hh = b.h + (b.y - ny); y = ny }
                    if h.y == 1 { hh = min(max(b.h + dy, minH), 1 - b.y) }
                    z.zones[i].x = x; z.zones[i].y = y; z.zones[i].w = w; z.zones[i].h = hh
                } }
                .onEnded { _ in base = nil })
    }

    private func edit(_ apply: (GestureZone, Int) -> Void) {
        z.selected = zone.id
        TouchControlsModel.shared.selected = nil
        guard zone.locked != true, let i = z.index(of: zone.id) else { return }
        if base == nil { base = z.zones[i] }
        if let b = base { apply(b, i) }
    }

    private var caption: String {
        switch zone.kind {
        case .stick: return "Stick: " + (zone.mouseStick == true ? "Mouse" : GestureZonePanel.name(zone.stick))
        case .look:  return "Look"
        case .swipe: return "Swipe: " + zone.directions.title
        }
    }
}

/// Settings for the selected zone, shown at the centre of the screen.
struct GestureZonePanel: View {
    let zone: GestureZone
    let screen: CGSize
    @ObservedObject private var z = GestureZonesModel.shared

    static let stickChoices: [ControlAction] = [.pad("LS"), .pad("RS"), .joystickWASD, .joystickArrows]
    static let pressChoices: [ControlAction] = [.none,
        .pad("D↑"), .pad("D↓"), .pad("D←"), .pad("D→"),
        .pad("A"), .pad("B"), .pad("X"), .pad("Y"), .pad("LB"), .pad("RB"), .pad("LT"), .pad("RT"),
        .pad("L3"), .pad("R3"), .pad("Menu"), .pad("View"),
        .key(0x26), .key(0x28), .key(0x25), .key(0x27), .key(0x20), .key(0x0D), .key(0x1B), .key(0x09),
        .key(0x10), .key(0x45), .key(0x51), .key(0x46), .mouseLeft, .mouseRight,
        .mouseMiddle, .scrollUp, .scrollDown]

    static func name(_ a: ControlAction) -> String {
        switch a {
        case .pad(let n): return PadBindings.displayName(n)
        case .joystickWASD: return "WASD"
        case .joystickArrows: return "Arrows"
        case .none: return "None"
        default: return a.label
        }
    }

    private var i: Int? { z.index(of: zone.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Gesture zone").font(.headline)
                Spacer()
                Button {
                    if let i { z.zones[i].locked = zone.locked == true ? nil : true }
                } label: { Image(systemName: zone.locked == true ? "lock.fill" : "lock.open") }
                .iconLabel(zone.locked == true ? "Unlock zone" : "Lock zone")
                // A locked zone has no delete button.
                if zone.locked != true {
                    Button(role: .destructive) {
                        if let i { z.zones.remove(at: i) }
                        z.selected = nil
                    } label: { Image(systemName: "trash") }
                    .iconLabel("Delete zone")
                }
                Button { z.selected = nil } label: { Image(systemName: "xmark") }
                .iconLabel("Close")
            }
            Picker("Kind", selection: binding(\.kind)) {
                ForEach(GestureZoneKind.allCases, id: \.self) { Text($0.title) }
            }.pickerStyle(.segmented)
            switch zone.kind {
            case .stick:
                row("Stick acts as", stickMenu)
                if zone.mouseStick == true {
                    hint("Moves the pointer or camera like a mouse. Push further to go faster.")
                }
                if GestureZoneView.thresholdEnabled {
                    row("When pushed far", menu(Binding(get: { zone.thresholdAction ?? .none },
                                                 set: { v in if let i { z.zones[i].thresholdAction = v == .none ? nil : v } }),
                                         Self.pressChoices))
                    hint("Also presses this when the stick is pushed all the way. For example Shift to sprint.")
                    if zone.thresholdAction != nil {
                        HStack {
                            Text("Push point").font(.subheadline)
                            Slider(value: Binding(get: { zone.thresholdAt ?? 0.9 },
                                                  set: { v in if let i { z.zones[i].thresholdAt = v } }), in: 0.5...1)
                            percent(zone.thresholdAt ?? 0.9)
                        }
                    }
                }
                if zone.mouseStick == true {
                    HStack {
                        Text("Mouse speed").font(.subheadline)
                        Slider(value: Binding(get: { zone.mouseStickSpeed ?? 1 },
                                              set: { v in if let i { z.zones[i].mouseStickSpeed = v } }), in: 0.25...3)
                        percent(zone.mouseStickSpeed ?? 1)
                    }
                    Toggle("Invert X", isOn: Binding(get: { zone.mouseInvertX ?? false },
                                                     set: { v in if let i { z.zones[i].mouseInvertX = v ? true : nil } }))
                        .font(.subheadline)
                    Toggle("Invert Y", isOn: Binding(get: { zone.mouseInvertY ?? MouseTuning.current.invertY },
                                                     set: { v in if let i { z.zones[i].mouseInvertY = v == MouseTuning.current.invertY ? nil : v } }))
                        .font(.subheadline)
                }
            case .look:
                EmptyView()
            case .swipe:
                Picker("Directions", selection: binding(\.directions)) {
                    ForEach(SwipeDirections.allCases, id: \.self) { Text($0.title) }
                }.pickerStyle(.segmented)
                ForEach(directionsShown, id: \.self) { d in
                    row(d.capitalized, menu(swipeBinding(d), Self.pressChoices))
                }
                row("Tap", menu(binding(\.tap), Self.pressChoices))
            }
            LayerButtons { mv in if let i { mv.apply(&z.zones, i) } }
            hint("Draw order: zones always sit under buttons.")
            HStack {
                Text(zone.kind == .swipe ? "Swipe length" : "Sensitivity").font(.subheadline)
                Slider(value: binding(\.sensitivity), in: 0.25...3)
                percent(zone.sensitivity)
            }
        }
        .padding(14)
        .frame(width: min(340, screen.width - 32))
        .foregroundStyle(.white)
        .background(GlassShape())
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.18), lineWidth: 1))
        // Panel gaps must not dismiss the selection beneath them: the editor's
        // dismissal area leaves the panel's column out (GestureZonePanel.column).
        .contentShape(Rectangle())
        .position(x: panelX, y: screen.height / 2)
    }

    /// The side of the screen the zone covers less of.
    private var panelX: CGFloat { Self.centerX(zone: zone, screen: screen) }

    private static func centerX(zone: GestureZone, screen: CGSize) -> CGFloat {
        let half = min(340, screen.width - 32) / 2 + 16
        return zone.x + zone.w / 2 < 0.5 ? screen.width - half : half
    }

    /// The full-height column the panel is centred in (its height follows its
    /// content), with a little slop, for the editor's dismissal area.
    static func column(zone: GestureZone, screen: CGSize) -> CGRect {
        let w = min(340, screen.width - 32) + 8
        return CGRect(x: centerX(zone: zone, screen: screen) - w / 2, y: 0, width: w, height: screen.height)
    }

    private var directionsShown: [String] {
        switch zone.directions {
        case .four: return GestureZone.directionNames
        case .horizontal: return ["left", "right"]
        case .vertical: return ["up", "down"]
        }
    }

    /// One line of plain-words help under a setting.
    private func hint(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.white.opacity(0.6))
            .fixedSize(horizontal: false, vertical: true)
    }
    private func percent(_ v: Double) -> some View {
        Text("\(Int((v * 100).rounded()))%").font(.caption.monospacedDigit())
            .foregroundStyle(.white.opacity(0.7)).frame(width: 44, alignment: .trailing)
    }

    private func row(_ title: String, _ content: some View) -> some View {
        HStack { Text(title).font(.subheadline); Spacer(); content }
    }

    /// The stick Output menu: the usual choices plus Mouse (unless MADEIRA_MOUSE_STICK = 0).
    private var stickMenu: some View {
        Menu {
            ForEach(Self.stickChoices, id: \.self) { a in
                Button(Self.name(a)) { if let i { z.zones[i].stick = a; z.zones[i].mouseStick = nil } }
            }
            if GestureZoneView.mouseStickEnabled {
                Button("Mouse") { if let i { z.zones[i].mouseStick = true } }
            }
        } label: {
            Text(zone.mouseStick == true ? "Mouse" : Self.name(zone.stick)).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(.white.opacity(0.15)))
        }
    }

    private func menu(_ b: Binding<ControlAction>, _ choices: [ControlAction]) -> some View {
        Menu {
            ForEach(choices, id: \.self) { a in Button(Self.name(a)) { b.wrappedValue = a } }
        } label: {
            Text(Self.name(b.wrappedValue)).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(.white.opacity(0.15)))
        }
    }

    private func binding<T>(_ path: WritableKeyPath<GestureZone, T>) -> Binding<T> {
        Binding(get: { zone[keyPath: path] },
                set: { v in if let i { z.zones[i][keyPath: path] = v } })
    }
    private func swipeBinding(_ d: String) -> Binding<ControlAction> {
        Binding(get: { zone.swipe[d] ?? .none },
                set: { v in if let i { z.zones[i].swipe[d] = v } })
    }
}

// MARK: - Layering

/// Later items draw on top and take touches first; this moves one item in that order.
enum LayerMove: CaseIterable {
    case front, forward, backward, back
    var icon: String {
        switch self {
        case .front: "arrow.up.to.line"; case .forward: "arrow.up"
        case .backward: "arrow.down"; case .back: "arrow.down.to.line"
        }
    }
    var label: String {
        switch self {
        case .front: "Bring to front"; case .forward: "Bring forward"
        case .backward: "Send backward"; case .back: "Send to back"
        }
    }
    func apply<T>(_ a: inout [T], _ i: Int) {
        let item = a.remove(at: i)
        let j: Int
        switch self {
        case .front: j = a.count
        case .forward: j = min(i + 1, a.count)
        case .backward: j = max(i - 1, 0)
        case .back: j = 0
        }
        a.insert(item, at: j)
    }
}

/// The four layer buttons, for the control and zone settings panels.
struct LayerButtons: View {
    let move: (LayerMove) -> Void
    var body: some View {
        HStack(spacing: 0) {
            Text("Draw order").font(.subheadline).foregroundStyle(.white.opacity(0.7))
            Spacer()
            ForEach(LayerMove.allCases, id: \.self) { m in
                Button { move(m) } label: {
                    Image(systemName: m.icon).font(.system(size: 15))
                        .foregroundStyle(.white).frame(width: 40, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(m.label)
            }
        }
    }
}
