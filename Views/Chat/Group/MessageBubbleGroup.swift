import SwiftUI

struct MessageBubbleGroup: View {
    let message: Message
    let isCurrentUser: Bool
    let sender: User?
    
    @StateObject private var player = AudioPlayer()

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if !isCurrentUser {
                avatarSection
            } else {
                Spacer(minLength: 60)
            }
            
            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                // 1. Имя отправителя (над пузырьком)
                Text(displayName)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(isCurrentUser ? .blue.opacity(0.8) : .secondary)
                    .padding(.horizontal, 4)
                
                // 2. Пузырек сообщения
                VStack(alignment: .trailing, spacing: 4) {
                    if message.type == .voice, let base64 = message.audioBase64 {
                        voiceMessageView(base64: base64)
                    } else {
                        Text(message.text ?? "")
                            .font(.system(size: 16))
                            .multilineTextAlignment(.leading)
                    }
                    
                    // Время и статус внутри пузырька
                    HStack(spacing: 4) {
                        Text(formatDate(message.timestamp))
                            .font(.system(size: 10, weight: .medium))
                        
                        if isCurrentUser {
                            Image(systemName: "checkmark")
                                .font(.system(size: 9, weight: .bold))
                        }
                    }
                    .opacity(0.6)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    ZStack {
                        if isCurrentUser {
                            LinearGradient(
                                colors: [Color.blue, Color(red: 0.1, green: 0.45, blue: 0.95)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        } else {
                            Color(.secondarySystemBackground)
                        }
                    }
                )
                .foregroundColor(isCurrentUser ? .white : .primary)
                .clipShape(ModernChatShape(isCurrentUser: isCurrentUser))
                .shadow(color: .black.opacity(0.03), radius: 5, x: 0, y: 2)
            }
            
            if isCurrentUser {
                avatarSection
            } else {
                Spacer(minLength: 60)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    // MARK: - Voice View
    private func voiceMessageView(base64: String) -> some View {
        HStack(spacing: 8) {
            Button {
                player.isPlaying ? player.stopPlayback() : player.playMessage(base64String: base64, messageId: message.id)
            } label: {
                Image(systemName: player.isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(isCurrentUser ? .blue : .white)
                    .frame(width: 28, height: 28)
                    .background(isCurrentUser ? Color.white : Color.blue)
                    .clipShape(Circle())
            }
            
            HStack(spacing: 2) {
                ForEach(0..<10) { i in
                    Capsule()
                        .fill(isCurrentUser ? Color.white.opacity(0.6) : Color.blue.opacity(0.4))
                        .frame(width: 2, height: CGFloat.random(in: 8...20))
                }
            }
            Text("").font(.system(size: 11, weight: .bold))
        }
        .padding(.vertical, 4)
    }

    private var displayName: String {
        let name = sender?.username ?? "Пользователь"
        return isCurrentUser ? "\(name) - Вы" : name
    }

    private var avatarSection: some View {
        AvatarView(
            urlString: sender?.avatarURL ?? "",
            name: sender?.username ?? "?",
            id: sender?.id ?? "unknown",
            size: 34
        )
        .offset(y: 16) // Опускаем к самому сообщению
    }

    private func formatDate(_ timestamp: TimeInterval) -> String {
        let date = Date(timeIntervalSince1970: timestamp)
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

// MARK: - Форма пузырька (Bubble Shape)
struct ModernChatShape: Shape {
    let isCurrentUser: Bool
    
    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [
                .topLeft,
                .topRight,
                isCurrentUser ? .bottomLeft : .bottomRight // Острый угол смотрит на аватарку
            ],
            cornerRadii: CGSize(width: 18, height: 18)
        )
        return Path(path.cgPath)
    }
}
