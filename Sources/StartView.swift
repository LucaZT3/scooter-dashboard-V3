import SwiftUI

struct StartView: View {
    @EnvironmentObject var scooter: ScooterManager
    @AppStorage("language") private var language = "de"
    @State private var showDashboard = false
    @State private var showSettings = false

    var body: some View {
        ZStack {
            AppBackground()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Spacer()
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
                    }
                    .foregroundStyle(.primary)
                }

                Text("Scooter\nDashboard")
                    .font(.system(size: 44, weight: .semibold))
                    .padding(.top, 32)
                Text(scooter.statusText).foregroundStyle(.secondary).padding(.top, 12)

                Button {
                    scooter.isScanning ? scooter.stopScan() : scooter.startScan()
                } label: {
                    Label(scooter.isScanning ? tr("Suche stoppen", "Stop searching") : tr("Roller suchen", "Find scooters"),
                          systemImage: "dot.radiowaves.left.and.right")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(Color.primary, in: Capsule())
                        .foregroundStyle(Color(.systemBackground))
                }
                .padding(.top, 36)

                Text(tr("IN DER NÄHE", "NEARBY"))
                    .font(.caption).tracking(1.5).foregroundStyle(.secondary)
                    .padding(.top, 40)

                ScrollView {
                    ForEach(scooter.found) { s in
                        Button {
                            scooter.connect(s)
                            showDashboard = true
                        } label: {
                            HStack {
                                Text(s.name).font(.title3)
                                Spacer()
                                Text("\(s.rssi) dBm").font(.footnote).foregroundStyle(.secondary)
                                Image(systemName: "cellularbars",
                                      variableValue: min(max(Double(s.rssi + 90) / 50, 0), 1))
                            }
                            .padding(.vertical, 18)
                        }
                        .foregroundStyle(.primary)
                        Divider()
                    }
                }

                Spacer(minLength: 0)

                Toggle(tr("Alle Bluetooth-Geräte zeigen", "Show all Bluetooth devices"), isOn: $scooter.showAllDevices)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 16)

                Button {
                    scooter.startDemo()
                    showDashboard = true
                } label: {
                    Text(tr("Demo-Modus", "Demo mode"))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .overlay(Capsule().stroke(Color.secondary.opacity(0.5)))
                }
                .foregroundStyle(.primary)
            }
            .padding(24)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $showDashboard) { DashboardView() }
    }
}
