import UIKit
import SwiftUI
import AVFAudio
import MediaPlayer

struct HFPPlayerView: View {

    @State private var status = "Noch nicht aktiviert"
    @State private var routeInfo = "Keine Informationen"
    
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

        }
        .padding()
    }

    private func activateHFP() {

        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.allowBluetoothHFP]
            )

            try audioSession.setActive(true)

            status = "HFP-Audio aktiviert"

            updateRoute()

        } catch {
            status = "Fehler: \(error.localizedDescription)"
        }
    }

    private func updateRoute() {

        let outputs = audioSession.currentRoute.outputs
        let inputs = audioSession.availableInputs ?? []

        var information = "Aktuelle Audioausgänge:\n"

        for output in outputs {
            information += "- \(output.portName)\n"
            information += "  Typ: \(output.portType.rawValue)\n"
        }

        information += "\nVerfügbare Eingänge:\n"

        for input in inputs {
            information += "- \(input.portName)\n"
            information += "  Typ: \(input.portType.rawValue)\n"
        }

        routeInfo = information
    }
}

struct HFPRoutePicker: UIViewRepresentable {

    func makeUIView(context: Context) -> MPVolumeView {

        let picker = MPVolumeView()

        picker.showsVolumeSlider = false
        picker.showsRouteButton = true

        return picker
    }

    func updateUIView(
        _ uiView: MPVolumeView,
        context: Context
    ) {}
}