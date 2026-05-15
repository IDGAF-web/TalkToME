import SwiftUI
import FirebaseFirestore

struct NewChatView: View {

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var authVM: AuthViewModel
    @StateObject private var searchVM = UserGlobalSearchViewModel()

    @State private var isLoading = false
    @State private var selectedChat: Chat?

    var body: some View {
        NavigationStack {

            List(searchVM.users) { user in
                Button {
                    Task { await startChat(with: user) }
                } label: {
                    userRow(user)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Новый чат")
            .navigationBarTitleDisplayMode(.inline)

            .searchable(text: $searchVM.searchText)
            .onChange(of: searchVM.searchText) { _ in
                Task { @MainActor in
                    searchVM.search()
                }
            }


            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Отмена") { dismiss() }
                }
            }

            .overlay {
                if isLoading {
                    ProgressView()
                }
            }

            .navigationDestination(item: $selectedChat) { chat in
                if let currentUserId = authVM.currentUser?.id {
                    ChatView(
                        viewModel: ChatViewModel(
                            chat: chat,
                            currentUserId: currentUserId
                        )
                    )
                }
            }
        }
    }

    // MARK: - UI Row
    private func userRow(_ user: User) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "person.circle.fill")
                .resizable()
                .frame(width: 42, height: 42)
                .foregroundColor(.blue.opacity(0.35))

            VStack(alignment: .leading, spacing: 2) {
                // Используем ?? "" чтобы убрать "Optional"
                Text(user.username)
                    .fontWeight(.semibold)

                // Добавляем ?? "" и для никнейма
                Text("@\(user.nickname ?? "id")")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Create / Open Chat
    @MainActor
    private func startChat(with user: User) async {
        guard
            let currentId = authVM.currentUser?.id,
            let targetId = user.id,
            !isLoading
        else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            let db = Firestore.firestore()

            let query = db.collection("chats")
                .whereField("isGroup", isEqualTo: false)
                .whereField("participantIds", arrayContains: currentId)

            let snapshot = try await query.getDocuments()
            let chats = snapshot.documents.compactMap {
                try? $0.data(as: Chat.self)
            }

            if let existing = chats.first(
                where: { Set($0.participantIds) == Set([currentId, targetId]) }
            ) {
                selectedChat = existing
                return
            }

            let ref = db.collection("chats").document()
            let now = Date()

            let newChat = Chat(
                participantIds: [currentId, targetId],
                lastMessage: nil,
                lastMessageSenderId: nil,
                lastMessageTimestamp: now,
                isGroup: false,
                chatName: user.username,
                chatPhotoURL: nil,
                createdAt: now,
                updatedAt: now,
                unreadCounts: [currentId: 0, targetId: 0]
            )

            try ref.setData(from: newChat)

            let snap = try await ref.getDocument()
            let created = try snap.data(as: Chat.self)
            selectedChat = created

        } catch {
            print("❌ Chat create error:", error.localizedDescription)
        }
    }
}
