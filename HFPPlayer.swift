import SwiftUI
import AVFAudio
import MediaPlayer
import Combine
import UIKit

struct HFPPlayerView: View {
    @State private var sessionIsActive = false
    @State private var routeInfo = "Audioausgang wird ermittelt …"
    @State private var isHFPOutputConnected = false
    @State private var testMessage = "Noch kein Testton abgespielt."
    @State private var testTonePlayer: AVAudioPlayer?

    private let audioSession = AVAudioSession.sharedInstance()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mercedes HFP Player")
                        .font(.largeTitle.bold())
                        .fixedSize(horizontal: false, vertical: true)

                    Text("Bluetooth-Freisprechkanal prüfen")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)

                sectionCard(title: "HFP-Verbindung", symbol: "phone.connection") {
                    Button(action: activateHFP) {
                        Label(
                            sessionIsActive ? "HFP erneut aktivieren" : "HFP-Audio aktivieren",
                            systemImage: "antenna.radiowaves.left.and.right"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    infoRow(
                        message: sessionIsActive
                            ? "Audio-Session ist aktiviert."
                            : "Noch nicht aktiviert.",
                        symbol: sessionIsActive ? "checkmark.circle.fill" : "info.circle.fill",
                        tint: sessionIsActive ? .green : .secondary
                    )
                }

                sectionCard(title: "Audioausgang", symbol: "hifispeaker") {
                    Text("Wähle hier die Mercedes-Freisprecheinrichtung aus.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Label("Ausgabegerät wählen", systemImage: "airplayaudio")
                            .font(.body)

                        Spacer(minLength: 12)

                        HFPRoutePicker()
                            .frame(width: 52, height: 44)
                            .accessibilityLabel("Bluetooth-Audioausgang auswählen")
                    }
                    .padding(.horizontal, 12)
                    .background(
                        Color(uiColor: .tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12)
                    )

                    Button(action: updateRoute) {
                        Label("Ausgang aktualisieren", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    infoRow(
                        message: routeInfo,
                        symbol: isHFPOutputConnected ? "checkmark.circle.fill" : "bluetooth.slash",
                        tint: isHFPOutputConnected ? .green : .orange
                    )
                }

                sectionCard(title: "Testton", symbol: "waveform") {
                    Button(action: playTestTone) {
                        Label("Testton abspielen", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!sessionIsActive || !isHFPOutputConnected)

                    Text(testtonHinweis)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    infoRow(
                        message: testMessage,
                        symbol: "speaker.wave.2",
                        tint: .secondary
                    )
                }
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .onAppear(perform: updateRoute)
        .onReceive(
            NotificationCenter.default.publisher(
                for: AVAudioSession.routeChangeNotification
            )
        ) { _ in
            updateRoute()
        }
    }

    private var testtonHinweis: String {
        if !sessionIsActive {
            return "Aktiviere zuerst HFP-Audio."
        }

        if !isHFPOutputConnected {
            return "Verbinde das iPhone mit dem Mercedes und wähle ihn als Audioausgang."
        }

        return "Der kurze Testton wird über den angezeigten Ausgang abgespielt."
    }

    private func activateHFP() {
        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.allowBluetooth]
            )

            try audioSession.setActive(true)
            sessionIsActive = true
            updateRoute()
        } catch {
            sessionIsActive = false
            testMessage = "Fehler beim Aktivieren: \(error.localizedDescription)"
        }
    }

    private func updateRoute() {
        let outputs = audioSession.currentRoute.outputs
        let inputs = audioSession.availableInputs ?? []

        let hfpOutput = outputs.first {
            $0.portType == .bluetoothHFP
        }

        isHFPOutputConnected = (hfpOutput != nil)

        if let hfpOutput {
            routeInfo = "\(hfpOutput.portName)\nBluetooth-HFP verbunden"
        } else if outputs.isEmpty {
            routeInfo = "Kein aktiver Audioausgang gemeldet.\nMercedes-HFP ist nicht verbunden."
        } else {
            let currentOutputs = outputs.map {
                "\($0.portName) — \($0.portType.rawValue)"
            }
            routeInfo = currentOutputs.joined(separator: "\n")
            routeInfo += "\n\nMercedes-HFP ist aktuell nicht verbunden."
        }

        if !inputs.isEmpty {
            let inputNames = inputs.map {
                "\($0.portName) — \($0.portType.rawValue)"
            }
            routeInfo += "\n\nVerfügbare Eingänge:\n"
            routeInfo += inputNames.joined(separator: "\n")
        }
    }

    private func playTestTone() {
        guard sessionIsActive else {
            testMessage = "Testton nicht gestartet: HFP-Audio ist nicht aktiviert."
            return
        }

        guard isHFPOutputConnected else {
            testMessage = "Testton nicht gestartet: Kein Bluetooth-HFP-Ausgang verbunden."
            updateRoute()
            return
        }

        do {
            let player = try AVAudioPlayer(data: makeTestToneWAV())
            player.volume = 0.35
            player.prepareToPlay()
            testTonePlayer = player

            guard player.play() else {
                testMessage = "Der Testton konnte nicht gestartet werden."
                return
            }

            let outputName = audioSession.currentRoute.outputs
                .first(where: { $0.portType == .bluetoothHFP })?
                .portName ?? "Bluetooth-HFP"

            testMessage = "Testton läuft über \(outputName)."
            updateRoute()
        } catch {
            testMessage = "Fehler beim Erzeugen des Testtons: \(error.localizedDescription)"
        }
    }

    private func makeTestToneWAV() -> Data {
        let sampleRate: UInt32 = 16_000
        let duration = 0.6
        let frequency = 1_000.0
        let sampleCount = Int(Double(sampleRate) * duration)

        var pcmData = Data()
        pcmData.reserveCapacity(sampleCount * 2)

        for index in 0..<sampleCount {
            let time = Double(index) / Double(sampleRate)
            let attack = min(1.0, time * 40.0)
            let remainingTime = Double(sampleCount - index) / Double(sampleRate)
            let release = min(1.0, remainingTime * 40.0)
            let envelope = min(attack, release)

            let wave = sin(2.0 * Double.pi * frequency * time)
            let sampleValue = wave * envelope * 0.35
            let sample = Int16(sampleValue * Double(Int16.max))

            appendUInt16LE(UInt16(bitPattern: sample), to: &pcmData)
        }

        let channels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let blockAlign: UInt16 = channels * (bitsPerSample / 8)
        let byteRate = sampleRate * UInt32(blockAlign)
        let dataSize = UInt32(pcmData.count)

        var wavData = Data()
        wavData.append(contentsOf: "RIFF".utf8)
        appendUInt32LE(36 + dataSize, to: &wavData)
        wavData.append(contentsOf: "WAVE".utf8)
        wavData.append(contentsOf: "fmt ".utf8)
        appendUInt32LE(16, to: &wavData)
        appendUInt16LE(1, to: &wavData)
        appendUInt16LE(channels, to: &wavData)
        appendUInt32LE(sampleRate, to: &wavData)
        appendUInt32LE(byteRate, to: &wavData)
        appendUInt16LE(blockAlign, to: &wavData)
        appendUInt16LE(bitsPerSample, to: &wavData)
        wavData.append(contentsOf: "data".utf8)
        appendUInt32LE(dataSize, to: &wavData)
        wavData.append(pcmData)

        return wavData
    }

    private func appendUInt16LE(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(value & 0x00FF))
        data.append(UInt8((value >> 8) & 0x00FF))
    }

    private func appendUInt32LE(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(value & 0x000000FF))
        data.append(UInt8((value >> 8) & 0x000000FF))
        data.append(UInt8((value >> 16) & 0x000000FF))
        data.append(UInt8((value >> 24) & 0x000000FF))
    }

    private func sectionCard<Content: View>(
        title: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: symbol)
                .font(.headline)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18)
        )
    }

    private func infoRow(
        message: String,
        symbol: String,
        tint: Color
    ) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            Color(uiColor: .tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 12)
        )
    }
}

struct HFPRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let picker = MPVolumeView()
        picker.showsVolumeSlider = false
        picker.showsRouteButton = true
        return picker
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}