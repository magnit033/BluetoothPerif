import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var ble: BLEPeripheralController

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 16) {
                Group {
                    row(title: "Bluetooth state", value: ble.bluetoothStateDescription)
                    row(title: "Advertising", value: ble.isAdvertising ? "ON" : "OFF")
                    row(title: "Service UUID", value: "7F12A8F1-07F1-4B89-8655-7C3B8DF10A01")
                    row(title: "Characteristic UUID", value: "7F12A8F1-07F1-4B89-8655-7C3B8DF10A02")
                    row(title: "Last write", value: ble.lastWriteHex)
                }

                HStack(spacing: 12) {
                    Button("Start / Restart advertising") {
                        ble.restartAdvertising()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Stop") {
                        ble.stopAdvertising()
                    }
                    .buttonStyle(.bordered)
                }

                if !ble.restoreEvents.isEmpty {
                    Text("Events")
                        .font(.headline)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(ble.restoreEvents.indices, id: \.self) { index in
                                Text("• \(ble.restoreEvents[index])")
                                    .font(.footnote)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 180)
                }

                Spacer()
            }
            .padding()
            .navigationTitle("BLE Peripheral")
        }
        .onAppear {
            ble.start()
        }
    }

    @ViewBuilder
    private func row(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.body)
        }
    }
}
