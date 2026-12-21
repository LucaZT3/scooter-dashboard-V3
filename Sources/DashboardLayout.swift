import SwiftUI

// MARK: - Welche Elemente es gibt
enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case controllerTemp, motorTemp, battery, batteryTemp, voltage, current, power, minimap
    case brake, tripDistance, tripTime, maxSpeed, avgSpeed, range, odometer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .controllerTemp: return tr("Controller", "Controller")
        case .motorTemp:      return tr("Motor", "Motor")
        case .battery:        return tr("Akku", "Battery")
        case .batteryTemp:    return tr("Akku-Temp.", "Battery temp.")
        case .voltage:        return tr("Spannung", "Voltage")
        case .current:        return tr("Strom", "Current")
        case .power:          return tr("Leistung", "Power")
        case .minimap:        return tr("Minimap", "Minimap")
        case .brake:          return tr("Bremsen", "Braking")
        case .tripDistance:   return tr("Fahrtstrecke", "Trip distance")
        case .tripTime:       return tr("Fahrzeit", "Ride time")
        case .maxSpeed:       return tr("Höchstwert", "Top speed")
        case .avgSpeed:       return tr("Ø Tempo", "Avg. speed")
        case .range:          return tr("Reichweite", "Range")
        case .odometer:       return tr("Gesamt-km", "Odometer")
        }
    }
}

/// Position und Größe als Anteil (0...1) der Dashboard-Fläche, so passt es auf jedes iPhone.
struct DashWidget: Codable, Identifiable, Equatable {
    var kind: WidgetKind
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    var id: String { kind.rawValue }
}

final class DashboardLayoutStore: ObservableObject {
    private let key = "dashboardLayout.v2"

    static let defaults: [DashWidget] = [
        DashWidget(kind: .controllerTemp, x: 0.00, y: 0.00, w: 0.31, h: 0.30),
        DashWidget(kind: .motorTemp,      x: 0.33, y: 0.00, w: 0.36, h: 0.30),
        DashWidget(kind: .battery,        x: 0.71, y: 0.00, w: 0.29, h: 0.30),
        DashWidget(kind: .voltage,        x: 0.00, y: 0.32, w: 0.31, h: 0.17),
        DashWidget(kind: .current,        x: 0.33, y: 0.32, w: 0.31, h: 0.17),
        DashWidget(kind: .power,          x: 0.66, y: 0.32, w: 0.34, h: 0.17),
        DashWidget(kind: .minimap,        x: 0.00, y: 0.51, w: 1.00, h: 0.49)
    ]

    @Published var items: [DashWidget] {
        didSet { save() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "dashboardLayout.v2"),
           let saved = try? JSONDecoder().decode([DashWidget].self, from: data) {
            items = saved
        } else {
            items = Self.defaults
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    var hidden: [WidgetKind] {
        WidgetKind.allCases.filter { kind in !items.contains { $0.kind == kind } }
    }

    func add(_ kind: WidgetKind) {
        guard !items.contains(where: { $0.kind == kind }) else { return }
        let w = kind == .minimap ? 1.0 : (kind == .motorTemp ? 0.36 : 0.31)
        let h = kind == .minimap ? 0.45 : (kind == .motorTemp || kind == .battery || kind == .controllerTemp ? 0.30 : 0.17)
        items.append(DashWidget(kind: kind, x: min(0.3, 1 - w), y: min(0.35, 1 - h), w: w, h: h))
    }

    func remove(_ kind: WidgetKind) { items.removeAll { $0.kind == kind } }

    func update(_ widget: DashWidget) {
        guard let i = items.firstIndex(where: { $0.kind == widget.kind }) else { return }
        items[i] = widget
    }

    func reset() { items = Self.defaults }
}
