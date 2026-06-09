import SwiftUI

struct NotesModeView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var isFocused: Bool

    private var dictation: SpeechDictationService { appState.speechDictationService }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Snabbanteckning")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))

                Spacer()

                dictationButton

                Text("\(appState.notesStore.wordCount) ord")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))

                Button {
                    appState.notesStore.clear()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
                }
                .buttonStyle(.plain)
                .help("Rensa")
            }

            if case .denied(let message) = dictation.state {
                Text(message)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange.opacity(0.9))
            }

            if dictation.isListening {
                DictationIndicator()
            }

            TextEditor(text: Binding(
                get: { appState.notesStore.text },
                set: { appState.notesStore.text = $0 }
            ))
                .font(.system(size: 13))
                .foregroundStyle(.white)
                .scrollContentBackground(.hidden)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .focused($isFocused)
                .frame(height: 100)
                .onAppear { focusIfNeeded() }
                .onChange(of: appState.activeMode) { _, _ in focusIfNeeded() }
                .onChange(of: appState.isNotchExpanded) { _, _ in focusIfNeeded() }
                .onChange(of: isFocused) { _, focused in
                    appState.pinExpanded = focused
                }
        }
    }

    private var dictationButton: some View {
        Button {
            Task {
                await dictation.toggle(notesStore: appState.notesStore)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: dictation.isListening ? "mic.fill" : "mic")
                    .font(.system(size: 10, weight: .semibold))
                Text(dictation.isListening ? "Stopp" : "Diktera")
                    .font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(dictation.isListening ? Color.red.opacity(0.95) : .yellow.opacity(0.9))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.white.opacity(0.08))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("Diktera med Apples taligenkänning (gratis, lokalt)")
    }

    private func focusIfNeeded() {
        guard appState.activeMode == .notes, appState.isNotchExpanded else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            isFocused = true
        }
    }
}

struct DictationIndicator: View {
    var body: some View {
        HStack(spacing: 8) {
            AudioVisualizerView(isAnimating: true, barCount: 10, color: .white.opacity(0.65))
                .frame(width: 52, height: 14)
            Text("Lyssnar…")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background {
            Capsule()
                .fill(Color.black.opacity(0.55))
                .overlay {
                    Capsule()
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                }
        }
    }
}
