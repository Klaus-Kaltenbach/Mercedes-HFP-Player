import UIKit
import SwiftUI
import AVFAudio
import MediaPlayer

struct HFPPlayerView: View {
    @State private var status = "Noch nicht aktiviert"
    @State private var routeInfo = "Keine Informationen"
    @State private var isHFPActive = false
    @State private var testTonePlayer: AVAudioPlayer?

    private let audioSession = AVAudioSession.sharedInstance()

    var body: some View {
        VStack(spacing: 25) {
            Text("Mercedes HFP Player")
                .font(.largeTitle)
                .bold()

            Text("Bluetooth-Audiotest")
                .font(.headline)

            Button("HFP-Audio aktivieren") {
                activateHFP()
            }
            .buttonStyle(.borderedProminent)

            Text(status)
                .foregroundColor(.blue)
                .multilineTextAlignment(.center)

            Divider()

            Text("Bluetooth-Audioausgang")
                .font(.headline)

            HFPRoutePicker()

            Button("Audioausgang aktualisieren") {
                updateRoute()
            }
            .buttonStyle(.bordered)

            Text(routeInfo)
                .font(.footnote)
                .multilineTextAlignment(.center)

            Divider()

            Button("Testton abspielen") {
                playTestTone()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isHFPActive)

            Text("Spielt einen kurzen 1-kHz-Testton ab.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private func activateHFP() {
        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.allowBluetooth]
            )

            try audioSession.setActive(true)

            isHFPActive = true
            status = "HFP-Audio aktiviert. Wähle bei Bedarf Mercedes als Ausgabe."
            updateRoute()
        } catch {
            isHFPActive = false
            status = "Fehler beim Aktivieren: \(error.localizedDescription)"
        }
    }

    private func playTestTone() {
        guard isHFPActive else {
            status = "Bitte zuerst HFP-Audio aktivieren."
            return
        }

        do {
            let player = try AVAudioPlayer(data: makeTestToneWAV())
            player.volume = 0.35
            player.prepareToPlay()

            testTonePlayer = player

            guard player.play() else {
                status = "Der Testton konnte nicht gestartet werden."
                return
            }

            let outputs = audioSession.currentRoute.outputs
            let outputNames = outputs.map(\.portName).joined(separator: ", ")
            let isBluetoothHFP = outputs.contains {
                $0.portType == .bluetoothHFP
            }

            updateRoute()

            if isBluetoothHFP {
                status = "Testton läuft über Bluetooth-HFP (\(outputNames))."
            } else if outputNames.isEmpty {
                status = "Testton gestartet. Der Audioausgang ist nicht erkennbar."
            } else {
                status = "Testton gestartet, aber aktueller Ausgang: \(outputNames). Wähle Mercedes im Ausgabemenü."
            }
        } catch {
            status = "Fehler beim Erzeugen des Testtons: \(error.localizedDescription)"
        }
    }

    private func updateRoute() {
        let outputs = audioSession.currentRoute.outputs
        let inputs = audioSession.availableInputs ?? []

        var information = "Aktuelle Audioausgänge:\n"

        if outputs.isEmpty {
            information += "- Keine\n"
        } else {
            for output in outputs {
                information += "- \(output.portName)\n"
                information += "  Typ: \(output.portType.rawValue)\n"
            }
        }

        information += "\nVerfügbare Eingänge:\n"

        if inputs.isEmpty {
            information += "- Keine\n"
        } else {
            for input in inputs {
                information += "- \(input.portName)\n"
                information += "  Typ: \(input.portType.rawValue)\n"
            }
        }

        routeInfo = information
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
        appendUInt16LE(1, to: &wavData) // PCM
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