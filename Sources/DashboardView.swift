import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var scooter: ScooterManager
    @Environment(\.dismiss) private var dismiss
    @StateObject private var layout = DashboardLayoutStore()

    @AppStorage("language") private var language = "de"
    @AppStorage("useMph") private var useMph = false
    @AppStorage("useFahrenheit") private var useF = false
    @AppStorage("warnTemp") private var warnTemp = 120.0
    @AppStorage("batteryWarn") private var batteryWarn = 15.0
    @AppStorage("gaugeMax") private var gaugeMax = 70.0
    @AppStorage("speedStyle") private var speedStyle = "gauge"      // "gauge" oder "digital"
    @AppStorage("haptics") private var haptics = true
    @AppStorage("keepAwake") private var keepAwake = true

    @State private var showSettings = false
    @State private var blinkOn = false
    @State private var editMode = false
    @State private var selected: WidgetKind?
    @State private var interacting = false
    @State private var drawerOpen = false
    private let blinkTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    private var speed: Double { useMph ? scooter.data.speedKmh * 0.621371 : scooter.data.speedKmh }
    private var maxValue: Double { useMph ? (gaugeMax * 0.621371 / 5).rounded() * 5 : gaugeMax }
    private var unit: String { useMph ? "mph" : "km/h" }
    private var motorHot: Bool { (scooter.data.motorTemp ?? 0) >= warnTemp }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()

            VStack(spacing: 0) {
                topBar
                speedDisplay
                    .frame(height: speedStyle == "digital" ? 236 : 292)
                GeometryReader { geo in canvas(geo.size) }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 18)
            }

            if editMode {
                EditPanel(layout: layout, selected: $selected)
                    .padding(.bottom, 8)
                    .opacity(interacting ? 0.25 : 1)
                    .allowsHitTesting(!interacting)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                StatsDrawer(open: $drawerOpen)
                    .ignoresSafeArea(edges: .bottom)
                    .transition(.move(edge: .bottom))
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onReceive(blinkTimer) { _ in blinkOn.toggle() }
        .onChange(of: motorHot) { _, hot in
            if hot && haptics { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        }
        .onChange(of: keepAwake) { _, v in UIApplication.shared.isIdleTimerDisabled = v }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = keepAwake }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: Obere Leiste
    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                    editMode.toggle()
                    if editMode { drawerOpen = false } else { selected = nil }
                }
            } label: {
                Image(systemName: editMode ? "lock.open.fill" : "lock.fill")
                    .font(.title3.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: editMode)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
            }
            Spacer()
            if editMode {
                Text(tr("Layout bearbeiten", "Edit layout"))
                    .font(.subheadline.weight(.semibold))
                    .transition(.opacity)
                Spacer()
            }
            circleButton("gearshape.fill") { showSettings = true }
            circleButton("xmark") { scooter.disconnect(); dismiss() }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func circleButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
    }

    // MARK: Geschwindigkeit (Tacho oder Digital)
    @ViewBuilder
    private var speedDisplay: some View {
        if speedStyle == "digital" {
            VStack(spacing: 6) {
                Text("\(Int(speed.rounded()))")
                    .font(.system(size: 150, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .shadow(color: .blue.opacity(0.35), radius: 18)
                Text(unit).font(.title3.weight(.medium)).foregroundStyle(.secondary)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.12))
                        Capsule()
                            .fill(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * min(max(speed / maxValue, 0), 1)))
                    }
                }
                .frame(height: 8)
                .padding(.horizontal, 40)
                .padding(.top, 6)
            }
        } else {
            VStack(spacing: 0) {
                SpeedGauge(speed: speed, maxValue: maxValue)
                    .frame(height: 178)
                    .padding(.horizontal, 16)
                Text("\(Int(speed.rounded()))")
                    .font(.system(size: 88, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text(unit).font(.title3.weight(.medium)).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Freie Fläche mit den Elementen
    private func canvas(_ size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.items) { item in
                EditableWidget(
                    item: item,
                    canvas: size,
                    editing: editMode,
                    selected: selected == item.kind,
                    onSelect: { if selected != item.kind { selected = item.kind } },
                    onRemove: {
                        if selected == item.kind { selected = nil }
                        withAnimation { layout.remove(item.kind) }
                    },
                    onCommit: { layout.update($0) },
                    onInteract: { interacting = $0 },
                    content: AnyView(widgetContent(item.kind))
                )
                .zIndex(selected == item.kind ? 1 : 0)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder
    private func widgetContent(_ kind: WidgetKind) -> some View {
        let d = scooter.data
        let t = scooter.trip
        switch kind {
        case .controllerTemp:
            StatTile(title: kind.title, value: tempString(d.controllerTemp, f: useF))
        case .motorTemp:
            MotorTile(title: kind.title, temp: d.motorTemp, warnAt: warnTemp, blinkOn: blinkOn, useF: useF)
        case .battery:
            StatTile(title: kind.title, value: "\(d.batteryPercent) %", sub: tempString(d.batteryTemp, f: useF),
                     tint: Double(d.batteryPercent) <= batteryWarn ? .red : nil)
        case .batteryTemp:
            StatTile(title: kind.title, value: tempString(d.batteryTemp, f: useF))
        case .voltage:
            StatTile(title: kind.title, value: String(format: "%.1f V", d.voltage))
        case .current:
            StatTile(title: kind.title, value: String(format: "%.1f A", d.current))
        case .power:
            StatTile(title: kind.title, value: String(format: "%.0f W", d.powerWatt))
        case .brake:
            BrakeTile(title: kind.title, decel: t.brakeDecel)
        case .tripDistance:
            StatTile(title: kind.title, value: distance(t.distanceKm))
        case .tripTime:
            StatTile(title: kind.title, value: clock(t.movingSeconds))
        case .maxSpeed:
            StatTile(title: kind.title, value: speedText(t.maxSpeedKmh))
        case .avgSpeed:
            StatTile(title: kind.title, value: speedText(t.avgSpeedKmh))
        case .range:
            StatTile(title: kind.title, value: d.rangeKm.map { distance($0) } ?? "–")
        case .odometer:
            StatTile(title: kind.title, value: d.odometerKm.map { distance($0, digits: 0) } ?? "–")
        case .minimap:
            MiniMapView()
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 1))
                .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
        }
    }

    private func distance(_ km: Double, digits: Int = 2) -> String {
        String(format: "%.\(digits)f", useMph ? km * 0.621371 : km) + (useMph ? " mi" : " km")
    }
    private func speedText(_ kmh: Double) -> String {
        String(format: "%.0f ", useMph ? kmh * 0.621371 : kmh) + unit
    }
    private func clock(_ s: Double) -> String {
        let t = Int(s)
        return String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
    }
}

// MARK: - Ein Element, das man im Bearbeitungsmodus anfassen kann
struct EditableWidget: View {
    let item: DashWidget
    let canvas: CGSize
    let editing: Bool
    let selected: Bool
    let onSelect: () -> Void
    let onRemove: () -> Void
    let onCommit: (DashWidget) -> Void
    let onInteract: (Bool) -> Void
    let content: AnyView

    @State private var move = CGSize.zero
    @State private var grow = CGSize.zero
    @State private var pinch: CGFloat = 1

    private let snap = 0.025
    private let minW = 0.16
    private let minH = 0.09

    private func liveFrame() -> (x: Double, y: Double, w: Double, h: Double) {
        let cw = max(canvas.width, 1), ch = max(canvas.height, 1)
        var w = item.w * Double(pinch) + Double(grow.width / cw)
        var h = item.h * Double(pinch) + Double(grow.height / ch)
        w = min(max(w, minW), 1)
        h = min(max(h, minH), 1)
        var x = item.x + Double(move.width / cw)
        var y = item.y + Double(move.height / ch)
        x = min(max(x, 0), 1 - w)
        y = min(max(y, 0), 1 - h)
        return (x, y, w, h)
    }

    private func commit() {
        let f = liveFrame()
        func s(_ v: Double) -> Double { (v / snap).rounded() * snap }
        var w = min(max(s(f.w), minW), 1)
        var h = min(max(s(f.h), minH), 1)
        var x = min(max(s(f.x), 0), 1 - w)
        var y = min(max(s(f.y), 0), 1 - h)
        if x < snap { x = 0 }
        if y < snap { y = 0 }
        if 1 - (x + w) < snap { w = 1 - x }
        if 1 - (y + h) < snap { h = 1 - y }
        var n = item
        n.x = x; n.y = y; n.w = w; n.h = h
        onCommit(n)
        move = .zero; grow = .zero; pinch = 1
        onInteract(false)
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .onChanged { v in
                onSelect()
                onInteract(true)
                move = v.translation
            }
            .onEnded { _ in commit() }
    }

    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                onSelect()
                onInteract(true)
                pinch = v.magnification
            }
            .onEnded { _ in commit() }
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { v in
                onSelect()
                onInteract(true)
                grow = v.translation
            }
            .onEnded { _ in commit() }
    }

    var body: some View {
        let f = liveFrame()
        let fw = f.w * canvas.width
        let fh = f.h * canvas.height
        ZStack(alignment: .topLeading) {
            content.frame(width: fw, height: fh)
            if editing {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(selected ? Color.cyan : Color.white.opacity(0.4),
                            style: StrokeStyle(lineWidth: selected ? 2.5 : 1, dash: [6, 4]))
                    .frame(width: fw, height: fh)
                Button(action: onRemove) {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white, .red)
                }
                .padding(5)
            }
        }
        .frame(width: fw, height: fh, alignment: .topLeading)
        .overlay(alignment: .bottomTrailing) {
            if editing && selected {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.cyan, in: Circle())
                    .padding(6)
                    .highPriorityGesture(resizeGesture)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { if editing { onSelect() } }
        .gesture(moveGesture, including: editing ? .all : .none)
        .simultaneousGesture(pinchGesture, including: editing ? .all : .none)
        .position(x: f.x * canvas.width + fw / 2, y: f.y * canvas.height + fh / 2)
    }
}

// MARK: - Schwebendes Glas-Fenster für den Bearbeitungsmodus
struct EditPanel: View {
    @ObservedObject var layout: DashboardLayoutStore
    @Binding var selected: WidgetKind?
    @AppStorage("speedStyle") private var speedStyle = "gauge"
    @AppStorage("language") private var language = "de"

    var body: some View {
        VStack(spacing: 12) {
            Picker("", selection: $speedStyle) {
                Text(tr("Digital", "Digital")).tag("digital")
                Text(tr("Tacho", "Gauge")).tag("gauge")
            }
            .pickerStyle(.segmented)

            HStack(alignment: .top) {
                Text(selected == nil
                     ? tr("Tippe ein Element an. Verschieben: ziehen. Größe: Ecke ziehen oder mit zwei Fingern zoomen.",
                          "Tap an item. Move: drag. Size: drag the corner or pinch with two fingers.")
                     : tr("Ziehen zum Verschieben, Ecke ziehen oder zwei Finger zum Zoomen.",
                          "Drag to move, drag the corner or pinch to resize."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 8)
                Button(tr("Zurücksetzen", "Reset")) {
                    selected = nil
                    withAnimation { layout.reset() }
                }
                .font(.caption.weight(.semibold))
            }

            if !layout.hidden.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(layout.hidden) { kind in
                            Button {
                                withAnimation { layout.add(kind) }
                                selected = kind
                            } label: {
                                Label(kind.title, systemImage: "plus")
                                    .font(.footnote.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(.thinMaterial, in: Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 20, y: 8)
        .padding(.horizontal, 12)
    }
}

// MARK: - Schublade von unten mit vielen Zusatzdaten
struct StatsDrawer: View {
    @EnvironmentObject var scooter: ScooterManager
    @Binding var open: Bool
    @GestureState private var dragY: CGFloat = 0
    @AppStorage("useMph") private var useMph = false
    @AppStorage("language") private var language = "de"

    private let height: CGFloat = 440
    private let peek: CGFloat = 46

    private var restingOffset: CGFloat { open ? 0 : height - peek }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 4) {
                Capsule().fill(Color.secondary.opacity(0.6)).frame(width: 40, height: 5)
                Text(open ? tr("Schließen", "Close") : tr("Mehr Daten", "More data"))
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: peek)
            .contentShape(Rectangle())
            .onTapGesture { withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) { open.toggle() } }
            .gesture(
                DragGesture(coordinateSpace: .global)
                    .updating($dragY) { v, state, _ in state = v.translation.height }
                    .onEnded { v in
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                            if v.translation.height < -30 { open = true }
                            else if v.translation.height > 30 { open = false }
                        }
                    }
            )

            ScrollView(showsIndicators: false) { content }
        }
        .frame(height: height, alignment: .top)
        .background(.ultraThinMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28))
        .overlay(UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28)
            .stroke(Color.white.opacity(0.18), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 20, y: -4)
        .offset(y: min(max(restingOffset + dragY, 0), height - peek))
    }

    private var content: some View {
        let d = scooter.data
        let t = scooter.trip
        return VStack(alignment: .leading, spacing: 18) {
            brakeCard(t.brakeDecel, lever: d.brakeLever)

            section(tr("Fahrt", "Trip"), [
                (tr("Fahrtstrecke", "Distance"), dist(t.distanceKm)),
                (tr("Fahrzeit", "Ride time"), clock(t.movingSeconds)),
                (tr("Ø Tempo", "Avg. speed"), spd(t.avgSpeedKmh)),
                (tr("Höchstwert", "Top speed"), spd(t.maxSpeedKmh))
            ])

            section(tr("Roller", "Scooter"), [
                (tr("Reichweite", "Range"), d.rangeKm.map { dist($0) } ?? "–"),
                (tr("Gesamt-km", "Odometer"), d.odometerKm.map { dist($0, 0) } ?? "–"),
                (tr("Fahrmodus", "Mode"), d.mode ?? "–"),
                (tr("Rekuperation", "Regen level"), d.regenLevel.map { "\($0)" } ?? "–"),
                (tr("Tempomat", "Cruise control"), onOff(d.cruiseControl)),
                (tr("Rücklicht", "Tail light"), onOff(d.taillight)),
                (tr("Firmware", "Firmware"), d.firmware ?? "–"),
                (tr("Seriennummer", "Serial no."), d.serial ?? "–")
            ])

            Button(tr("Fahrtdaten zurücksetzen", "Reset trip data")) { scooter.resetTrip() }
                .font(.footnote.weight(.semibold))
                .padding(.bottom, 80)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
    }

    private func brakeCard(_ decel: Double, lever: Double?) -> some View {
        let level = min(max(decel / 3.0, 0), 1)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("Bremsen", "Braking")).font(.subheadline.weight(.semibold))
                Spacer()
                Text(String(format: "%.1f m/s²", decel)).font(.subheadline.monospacedDigit())
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.12))
                    Capsule()
                        .fill(LinearGradient(colors: [.green, .yellow, .red], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, g.size.width * level))
                }
            }
            .frame(height: 10)
            Text(tr("Bremshebel", "Brake lever") + ": " + (lever.map { String(format: "%.0f %%", $0) } ?? "–"))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func section(_ title: String, _ cells: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased()).font(.caption).tracking(1.5).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(cells, id: \.0) { c in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.0).font(.caption).foregroundStyle(.secondary)
                        Text(c.1).font(.headline.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private func onOff(_ b: Bool?) -> String {
        guard let b else { return "–" }
        return b ? tr("An", "On") : tr("Aus", "Off")
    }
    private func dist(_ km: Double, _ digits: Int = 2) -> String {
        String(format: "%.\(digits)f", useMph ? km * 0.621371 : km) + (useMph ? " mi" : " km")
    }
    private func spd(_ kmh: Double) -> String {
        String(format: "%.0f ", useMph ? kmh * 0.621371 : kmh) + (useMph ? "mph" : "km/h")
    }
    private func clock(_ s: Double) -> String {
        let t = Int(s)
        return String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
    }
}

// MARK: - Kacheln (Schrift wächst mit, wenn man sie größer zieht)
struct StatTile: View {
    let title: String
    let value: String
    var sub: String? = nil
    var tint: Color? = nil

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 70, g.size.width / 105), 0.7), 2.6)
            VStack(spacing: 2 * s) {
                Text(title)
                    .font(.system(size: 12 * max(s, 0.85), weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 22 * s, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint ?? Color.primary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                if let sub {
                    Text(sub)
                        .font(.system(size: 11 * max(s, 0.85)))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard()
    }
}

struct BrakeTile: View {
    let title: String
    let decel: Double

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 70, g.size.width / 105), 0.7), 2.6)
            let level = min(max(decel / 3.0, 0), 1)
            VStack(spacing: 4 * s) {
                Text(title)
                    .font(.system(size: 12 * max(s, 0.85), weight: .medium))
                    .foregroundStyle(.secondary)
                Text(String(format: "%.1f m/s²", decel))
                    .font(.system(size: 20 * s, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                ProgressView(value: level)
                    .tint(level > 0.66 ? .red : (level > 0.33 ? .orange : .green))
                    .padding(.horizontal, 10)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard()
    }
}

struct MotorTile: View {
    let title: String
    let temp: Double?
    let warnAt: Double
    let blinkOn: Bool
    let useF: Bool

    private var hot: Bool { (temp ?? 0) >= warnAt }
    private var iconColor: Color { hot ? (blinkOn ? .red : .gray) : .gray }

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 95, g.size.width / 130), 0.65), 2.6)
            Group {
                if g.size.height < 64 {
                    HStack(spacing: 8) {
                        icon(24)
                        Text(tempString(temp, f: useF))
                            .font(.system(size: 22 * s, weight: .heavy, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                    }
                } else {
                    VStack(spacing: 4 * s) {
                        icon(34 * s)
                        Text(tempString(temp, f: useF))
                            .font(.system(size: 34 * s, weight: .heavy, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        Text(hot ? tr("Pause machen", "Take a break") : title)
                            .font(.system(size: 12 * max(s, 0.85)))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 6)
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard(corner: 20)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.red, lineWidth: hot ? 2 : 0))
    }

    private func icon(_ size: CGFloat) -> some View {
        MotorIcon()
            .stroke(iconColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
    }
}

struct MotorIcon: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 32
        var p = Path()
        p.addRoundedRect(in: CGRect(x: 7 * s, y: 9 * s, width: 14 * s, height: 14 * s),
                         cornerSize: CGSize(width: 2.5 * s, height: 2.5 * s))
        for x in [11.0, 15.0] { p.move(to: CGPoint(x: x * s, y: 9 * s)); p.addLine(to: CGPoint(x: x * s, y: 23 * s)) }
        p.move(to: CGPoint(x: 21 * s, y: 16 * s)); p.addLine(to: CGPoint(x: 27 * s, y: 16 * s))
        p.move(to: CGPoint(x: 7 * s, y: 13 * s));  p.addLine(to: CGPoint(x: 4 * s, y: 13 * s))
        p.move(to: CGPoint(x: 7 * s, y: 19 * s));  p.addLine(to: CGPoint(x: 4 * s, y: 19 * s))
        return p
    }
}
