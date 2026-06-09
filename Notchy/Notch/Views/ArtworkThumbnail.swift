import SwiftUI

struct ArtworkThumbnail: View {
    let artwork: NSImage?
    let placeholderIcon: String
    var cornerRadius: CGFloat = 7
    var size: CGFloat = 42

    var body: some View {
        Group {
            if let artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .id(ObjectIdentifier(artwork))
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .overlay {
                        Image(systemName: placeholderIcon)
                            .font(.system(size: size * 0.32, weight: .medium))
                            .foregroundStyle(NotchyTheme.tertiary)
                    }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
