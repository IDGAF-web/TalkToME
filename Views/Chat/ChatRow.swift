import SwiftUI

struct ChatRow: View {
    let chat: Chat
    let currentUserId: String
    let typingUsers: [String]
    
    let userCache: [String: (name: String, isOnline: Bool, avatar: String?)]
    
    var body: some View {
        HStack(spacing: 16) {
            // MARK: - Аватар с индикатором онлайна
            ZStack(alignment: .bottomTrailing) {
                AvatarView(
                    urlString: chat.isGroup ? chat.chatPhotoURL : (chat.participantAvatarURL ?? chat.chatPhotoURL),
                    name: otherUserName,
                    id: otherUserId,
                    size: 60
                )
                
                if !chat.isGroup && (chat.isOnline ?? false) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 14, height: 14)
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 3))
                        .offset(x: 2, y: 2)
                }
            }
            
            // MARK: - Контент чата
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(otherUserName)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    Spacer()
                    if let timestamp = chat.lastMessageTimestamp {
                        Text(timestamp.formatted(.dateTime.hour().minute()))
                            .font(.system(size: 13))
                            .foregroundColor(.secondary.opacity(0.8))
                    }
                }
                
                HStack(alignment: .bottom) {
                    if !typingUsers.isEmpty {
                        HStack(spacing: 2) {
                            let firstId = typingUsers[0]
                            let firstName = userCache[firstId]?.name ?? "Кто-то"
                            
                            Text(firstName)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.blue)
                            
                            if typingUsers.count == 1 {
                                Text("печатает...")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.blue)
                            } else {
                                Text(" +\(typingUsers.count - 1) печатают...")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(.blue)
                            }
                        }
                        .lineLimit(1)
                    } else {
                        Text(chat.lastMessage ?? "Начните общение...")
                            .font(.system(size: 15))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    
                    Spacer()
                    
                    if let unreadCount = chat.unreadCounts[currentUserId], unreadCount > 0 {
                        Text("\(unreadCount)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.blue))
                    }
                }
            }

        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
                .shadow(color: Color.black.opacity(0.04), radius: 10, x: 0, y: 4)
        )
        .padding(.horizontal, 12)
    }
    
    private var otherUserId: String {
        chat.participantIds.first { $0 != currentUserId } ?? currentUserId
    }
    
    private var otherUserName: String {
        if chat.isGroup { return chat.chatName ?? "Группа" }
        return chat.chatName ?? "Пользователь"
    }
}

struct ChatRow_Previews: PreviewProvider {
    static var previews: some View {
        ChatRow(
            chat: Chat(id: "1", participantIds: ["user1", "user2"], isGroup: false), // Ваша модель Chat
            currentUserId: "user1",
            typingUsers: ["user2"],
            userCache: ["user2": (name: "Иван", isOnline: true, avatar: nil)]
        )
        .padding()
        .background(Color(.systemGroupedBackground))
    }
}
