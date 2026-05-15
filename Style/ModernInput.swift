import SwiftUI

struct ModernInput: View {
    let image: String
    let title: String
    @Binding var text: String
    var isSecure: Bool = false
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: image)
                .foregroundColor(.black.opacity(0.7))
                .font(.system(size: 18))
                .frame(width: 24)
            
            if isSecure {
                SecureField(title, text: $text)
            } else {
                TextField(title, text: $text)
                    .autocapitalization(.none)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 64)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }
}
