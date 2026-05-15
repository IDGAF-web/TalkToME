import SwiftUI
import FirebaseFirestore
import FirebaseDatabase
import FirebaseAuth
import Combine

struct ChatUserProfileView: View {
    let userId: String
    @State private var user: User?
    @State private var isLoading = true
    @State private var isOnline: Bool = false
    @State private var lastSeenDate: Date? = nil
    @State private var statusText: String = "был(а) недавно"
    
    @Environment(\.dismiss) var dismiss
    @State private var timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
    
    private let db = Firestore.firestore()
    private let rtdb = Database.database().reference()
    
    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            
            if isLoading {
                ProgressView("Загрузка профиля...")
            } else if let user = user {
                ScrollView {
                    VStack(spacing: 0) {
                        headerSection(user: user)
                        
                        VStack(spacing: 20) {
                            actionButtons
                            
                            // Секция BIO
                            if let bio = user.bio, !bio.isEmpty {
                                ProfileInfoBlock(title: "О себе") {
                                    Text(bio)
                                        .font(.subheadline)
                                        .foregroundColor(.primary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            
                            // Секция Контактов
                            ProfileInfoBlock(title: "Информация") {
                                VStack(spacing: 12) {
                                    InfoRowNew(label: "Никнейм", value: "@\(user.nickname ?? "id\(userId.prefix(5))")", icon: "at")
                                    Divider().padding(.leading, 34)
                                    InfoRowNew(label: "Почта", value: user.email ?? "Скрыто", icon: "envelope")
                                    if let phone = user.phoneNumber, !phone.isEmpty {
                                        Divider().padding(.leading, 34)
                                        InfoRowNew(label: "Телефон", value: phone, icon: "phone")
                                    }
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.top, 20)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task {
                await fetchUser()
                observeStatus()
            }
        }
        .onReceive(timer) { _ in
            updateStatusText()
        }
    }
    
    // MARK: - Subviews
    
    private func headerSection(user: User) -> some View {
        VStack(spacing: 12) {
            AvatarView(
                urlString: user.avatarURL,
                name: user.username,
                id: userId,
                size: 120
            )
            .overlay(
                Circle()
                    .stroke(Color(.systemBackground), lineWidth: 4)
            )
            .shadow(color: Color.black.opacity(0.1), radius: 8, y: 4)
            
            VStack(spacing: 4) {
                Text(user.username)
                    .font(.title2.bold())
                
                Text(statusText)
                    .font(.footnote)
                    .foregroundColor(isOnline ? .green : .secondary)
                    .fontWeight(isOnline ? .semibold : .regular)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .background(Color(.systemBackground))
    }
    
    private var actionButtons: some View {
        HStack(spacing: 15) {
            ActionButton(title: "Сообщение", icon: "bubble.left.fill", color: .blue) {
                // Логика перехода в чат
                dismiss()
            }
            
            ActionButton(title: "Позвонить", icon: "phone.fill", color: .green) {
                // Логика звонка
            }
        }
    }
    
    
    private func fetchUser() async {
        do {
            let snapshot = try await db.collection("users").document(userId).getDocument()
            if snapshot.exists {
                self.user = try snapshot.data(as: User.self)
            }
        } catch {
            print("❌ Ошибка загрузки юзера: \(error.localizedDescription)")
        }
        isLoading = false
    }

    private func observeStatus() {
        db.collection("users").document(userId).addSnapshotListener { snapshot, _ in
            let data = snapshot?.data()
            let showOnline = data?["showOnlineStatus"] as? Bool ?? true
            
            self.setupRealtimeObservers(canSeeOnline: showOnline)
        }
    }
    
    private func setupRealtimeObservers(canSeeOnline: Bool) {
        rtdb.child("users").child(userId).removeAllObservers()

        rtdb.child("users").child(userId).child("isOnline").observe(.value) { snapshot in
            let onlineFromDB = snapshot.value as? Bool ?? false
            
            withAnimation {
                self.isOnline = canSeeOnline ? onlineFromDB : false
                
                if self.isOnline {
                    self.lastSeenDate = nil
                }
                self.updateStatusText()
            }
        }

        rtdb.child("users").child(userId).child("lastSeen").observe(.value) { snapshot in
            if let ts = snapshot.value as? TimeInterval {
                self.lastSeenDate = canSeeOnline ? Date(timeIntervalSince1970: ts / 1000) : nil
                self.updateStatusText()
            }
        }
    }
    
    
    
    private func updateStatusText() {
        if isOnline {
            statusText = "в сети"
            return
        }
        
        guard let lastSeen = lastSeenDate else {
            statusText = "был(а) недавно"
            return
        }
        
        let interval = Date().timeIntervalSince(lastSeen)
        
        if interval < 60 {
            statusText = "был(а) только что"
        } else if interval < 3600 {
            let minutes = Int(interval / 60)
            statusText = "был(а) \(minutes) мин назад"
        } else if interval < 86400 {
            let hours = Int(interval / 3600)
            statusText = "был(а) \(hours) ч назад"
        } else if interval < 172800 {
            statusText = "был(а) вчера"
        } else {
            let formatter = DateFormatter()
            formatter.dateFormat = "d MMM"
            formatter.locale = Locale(identifier: "ru_RU")
            statusText = "был(а) \(formatter.string(from: lastSeen))"
        }
    }
}


struct InfoRow: View {
    let label: String
    let value: String
    let icon: String
    var color: Color = .blue
    
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .foregroundColor(color)
                .frame(width: 32, height: 32)
                .background(color.opacity(0.1))
                .cornerRadius(8)
            
            Text(label)
                .foregroundColor(.primary)
            
            Spacer()
            
            Text(value)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}


struct ProfileInfoBlock<Content: View>: View {
    let title: String
    let content: Content
    
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.leading, 10)
            
            VStack {
                content
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(16)
        }
    }
}

struct ActionButton: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.caption.bold())
            }
            .foregroundColor(color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(color.opacity(0.1))
            .cornerRadius(12)
        }
    }
}
