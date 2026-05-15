import FirebaseFirestore
import FirebaseAuth
import Foundation
import Combine

@MainActor
final class UserGlobalSearchViewModel: ObservableObject {

    @Published var searchText: String = ""
    @Published var users: [User] = []

    private let db = Firestore.firestore()
    private var allUsers: [User] = []
    private let currentUserId = Auth.auth().currentUser?.uid

    init() {
        Task { await loadUsers() }
    }

    private func loadUsers() async {
        guard let uid = currentUserId else { return }

        do {
            let snapshot = try await db.collection("users").getDocuments()

            let loaded = snapshot.documents.compactMap { doc -> User? in
                let data = doc.data()
                let id = doc.documentID
                guard id != uid else { return nil }

                return User(
                    id: id,
                    username: data["username"] as? String ?? "",
                    nickname: data["nickname"] as? String,
                    avatarURL: data["avatarURL"] as? String
                )
            }

            self.allUsers = loaded
            self.users = loaded

        } catch {
            print("❌ User load error:", error.localizedDescription)
        }
    }

    func search() {
        let q = searchText
            .lowercased()
            .trimmingCharacters(in: .whitespaces)

        guard !q.isEmpty else {
            users = allUsers
            return
        }

        users = allUsers
            .filter {
                $0.username.lowercased().contains(q) ||
                ($0.nickname ?? "").lowercased().contains(q)
            }
            .sorted { score($0, q) > score($1, q) }
    }

    private func score(_ user: User, _ q: String) -> Int {
        let name = user.username.lowercased()
        let nick = (user.nickname ?? "").lowercased()

        if name == q || nick == q { return 100 }
        if name.hasPrefix(q) || nick.hasPrefix(q) { return 80 }
        if name.contains(q) || nick.contains(q) { return 50 }
        return 0
    }
}
