import SwiftUI
import FirebaseFirestore 
import FirebaseAuth
import Combine
import FirebaseDatabase

// MARK: - ViewModel (Оставляем только ОДНУ версию в проекте)
class ChatGroupDetailViewModel: ObservableObject {
    @Published var participants: [User] = []
    @Published var isLeaving = false
    
    
    private let db = Firestore.firestore()
    private let rtDb = Database.database().reference()
    private var onlineHandles: [String: DatabaseHandle] = [:]
    
    func fetchParticipants(ids: [String]) {
        participants.removeAll()
        
        for userId in ids {
            db.collection("users").document(userId).getDocument { [weak self] snapshot, error in
                guard let self = self,
                      let snapshot = snapshot, snapshot.exists, error == nil,
                      let data = snapshot.data() else { return }
                
                var user = User(
                    id: userId,
                    username: data["username"] as? String ?? "User",
                    nickname: data["nickname"] as? String,
                    avatarURL: data["avatarURL"] as? String,
                    isOnline: false, // пока false, обновим через RTDB
                    lastSeen: Date()
                )
                
                DispatchQueue.main.async {
                    if !self.participants.contains(where: { $0.id == user.id }) {
                        self.participants.append(user)
                    }
                }
                
                let handle = self.rtDb.child("users").child(userId).child("isOnline")
                    .observe(.value) { [weak self] snapshot in
                        guard let self = self else { return }
                        DispatchQueue.main.async {
                            if let online = snapshot.value as? Bool,
                               let index = self.participants.firstIndex(where: { $0.id == userId }) {
                                self.participants[index].isOnline = online
                            }
                        }
                    }
                
                self.onlineHandles[userId] = handle
            }
        }
    }
    
    deinit {
        for (userId, handle) in onlineHandles {
            rtDb.child("users").child(userId).child("isOnline").removeObserver(withHandle: handle)
        }
    }

    func leaveGroup(chatId: String, userId: String, completion: @escaping () -> Void) {
        isLeaving = true
        let chatRef = db.collection("chats").document(chatId)
        
        chatRef.updateData([
            "participantIds": FieldValue.arrayRemove([userId])
        ]) { error in
            DispatchQueue.main.async {
                self.isLeaving = false
                if let error = error {
                    print("Ошибка при выходе: \(error.localizedDescription)")
                } else {
                    completion()
                }
            }
        }
    }
}


// MARK: - View
struct ChatGroupDetailView: View {
    let chat: Chat
    @StateObject private var viewModel = ChatGroupDetailViewModel()
    @Environment(\.dismiss) var dismiss
    @State private var goToChatList = false

    private var currentUserId: String {
        Auth.auth().currentUser?.uid ?? ""
    }
    
    var body: some View {
        NavigationStack {
            List {
                groupHeader
                
                Section(header: Text("Информация").font(.headline)) {
                    HStack {
                        Image(systemName: "person.3.fill")
                            .foregroundColor(.blue)
                        Text("Участников: \(chat.participantIds.count)")
                        Spacer()
                    }
                    
                    HStack {
                        Image(systemName: "calendar")
                            .foregroundColor(.orange)
                        Text("Создана: \(chat.createdAt.formatted(date: .abbreviated, time: .omitted))")
                        Spacer()
                    }
                }
                
                Section(header: Text("Участники").font(.headline)) {
                    if viewModel.participants.isEmpty {
                        ProgressView("Загрузка участников...")
                            .frame(maxWidth: .infinity)
                    } else {
                        ForEach(viewModel.participants) { user in
                            MemberRow(user: user)
                        }
                    }
                }
                
                Section {
                    Button(role: .destructive) {
                        if let chatId = chat.id {
                            viewModel.leaveGroup(chatId: chatId, userId: currentUserId) {
                                // После выхода из группы — открываем ChatListView
                                goToChatList = true
                            }
                        }
                    } label: {
                        HStack {
                            if viewModel.isLeaving {
                                ProgressView()
                            } else {
                                Text("Покинуть группу")
                                Spacer()
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                            }
                        }
                    }
                    .disabled(viewModel.isLeaving)


                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(chat.chatName ?? "Группа")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                viewModel.fetchParticipants(ids: chat.participantIds)
            }
        }
    }
    
    private var groupHeader: some View {
        VStack(spacing: 16) {
            AvatarView(
                urlString: chat.chatPhotoURL,
                name: chat.chatName ?? "Группа",
                id: chat.id ?? "group",
                size: 100
            )
            .shadow(color: .black.opacity(0.1), radius: 8)
            
            VStack(spacing: 4) {
                Text(chat.chatName ?? "Без названия")
                    .font(.title2.bold())
                Text("Участников: \(chat.participantIds.count)")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }
}

// MARK: - Row
struct MemberRow: View {
    let user: User
    
    var body: some View {
        HStack(spacing: 12) {
            AvatarView(
                urlString: user.avatarURL ?? "",
                name: user.username,
                id: user.id ?? "unknown",
                size: 40
            )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(user.username)
                    .font(.system(size: 16, weight: .medium))
                
                Text(user.isOnline ? "В сети" : "Не в сети")
                    .font(.system(size: 12))
                    .foregroundColor(user.isOnline ? .green : .secondary)
            }
            
            Spacer()
        }
    }
}



