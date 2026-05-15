import SwiftUI

struct TypingDotsAnimation: View {
    @State private var animStep = 0
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(Color.gray.opacity(0.6))
                    .frame(width: 6, height: 6)
                    .scaleEffect(animStep == index ? 1.3 : 1.0)
                    .animation(.easeInOut(duration: 0.4).repeatForever().delay(Double(index) * 0.2), value: animStep)
            }
        }
        .onAppear { animStep = 2 }
    }
}
