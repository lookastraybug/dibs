import SwiftUI

/// The first launch: gets the speech models.
struct WelcomeWindow: View {
    let dictation: Dictation
    let window: NSWindow?

    var body: some View {
        let download = dictation.download
        WindowPanel(window: window, title: "Dibs", width: 360) {
            VStack(spacing: 20) {
                if let problem = dictation.problem {
                    Text(problem).font(.system(size: 14)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                if let progress = download.progress {
                    Text(progress, format: .percent.precision(.fractionLength(0)))
                        .font(.system(size: 44, weight: .light))
                        .monospacedDigit()
                        .foregroundStyle(Theme.strongText)
                        .accessibilityHidden(true)
                    SoftBar(progress: progress)
                    Button("Cancel") { download.cancel() }.buttonStyle(SoftButton()).disabled(download.isPreparing)
                } else if dictation.state == .needsModels {
                    Button { Task { await dictation.getModels() } } label: {
                        HStack(spacing: 10) {
                            Text("Download")
                            Text(ModelDownload.size, format: .byteCount(style: .file))
                        }
                    }
                    .buttonStyle(SoftButton(isChosen: true))
                    .keyboardShortcut(.defaultAction)
                } else {
                    ProgressView().controlSize(.small).frame(height: 44)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}
