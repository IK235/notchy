import SwiftUI

struct NotesModeView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Snabbanteckning")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.7))

                Spacer()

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

    private func focusIfNeeded() {
        guard appState.activeMode == .notes, appState.isNotchExpanded else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            isFocused = true
        }
    }
}
