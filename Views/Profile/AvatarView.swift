import SwiftUI

struct AvatarView: View {
    let urlString: String?
    let name: String
    let id: String
    let size: CGFloat
    
    var body: some View {
        Group {
            if let urlString = urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { image in
                    image.resizable()
                        .scaledToFill()
                } placeholder: {
                    placeholderView
                }
            } else {
                placeholderView
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.78, style: .continuous))
    }
    
    private var placeholderView: some View {
        let baseColor = colorForUser(id: id, name: name)
        
        return ZStack {
            LinearGradient(
                colors: [baseColor, baseColor.opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.1), radius: 1, x: 0, y: 1)
        }
    }
    
    private func colorForUser(id: String, name: String) -> Color {
        let colors: [Color] = [.blue, .purple, .orange, .pink, .teal, .indigo, .green, .red]
        let combinedString = id + name
        let hash = combinedString.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return colors[hash % colors.count]
    }
}
