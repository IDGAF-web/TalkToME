import Foundation
import FirebaseAuth
import FirebaseFirestore

// MARK: - UserService
final class UserService {
    
    static let shared = UserService()
    private init() {}
    
    private let db = Firestore.firestore()
    
    // MARK: - Создание пользователя, если не существует
    func createUserIfNeeded(authUser: FirebaseAuth.User) async {
        do {
            let uid = authUser.uid
            let ref = db.collection("users").document(uid)
            let snapshot = try await ref.getDocument()
            if snapshot.exists { return }
            
            try await authUser.reload()
            let username = authUser.email?.components(separatedBy: "@").first ?? "user\(Int.random(in:1000...9999))"
            let nickname = username.lowercased() + String(Int.random(in: 10...999))
            
            let newUser = User(
                id: uid,
                username: username.lowercased(),
                nickname: nickname,
                email: authUser.email ?? "",
                avatarURL: authUser.photoURL?.absoluteString ?? "",
                bio: "",
                isOnline: true,
                lastSeen: Date(),
                createdAt: Date(),
                updatedAt: Date(),
                blockedUsers: [],
                contacts: []
            )
            
            try ref.setData(from: newUser)
            print("✅ User created: \(newUser)")
        } catch {
            print("🔥 Failed to create user: \(error)")
        }
    }

    
    // MARK: - Получить текущего пользователя
    func fetchCurrentUser() async throws -> User {
        guard let uid = Auth.auth().currentUser?.uid else {
            throw NSError(domain: "FirebaseAuth", code: -1, userInfo: [NSLocalizedDescriptionKey: "Пользователь не найден"])
        }
        
        let doc = try await db.collection("users").document(uid).getDocument()
        return try doc.data(as: User.self)
    }
    
    // MARK: - Получить пользователя по UID
    func fetchUser(uid: String) async throws -> User {
        let doc = try await db.collection("users").document(uid).getDocument()
        return try doc.data(as: User.self)
    }
    
    // MARK: - Обновление пользователя
    func updateUser(_ user: User) async throws {
        guard let id = user.id else { throw NSError(domain: "Firestore", code: -1) }
        try db.collection("users").document(id).setData(from: user, merge: true)
    }
    
    // MARK: - Поиск пользователей по username или nickname
    func searchUsers(query: String) async throws -> [User] {
        guard !query.isEmpty else { return [] }
        
        let queryLower = query.lowercased()
        
        let usernameSnapshot = try await db.collection("users")
            .whereField("username", isGreaterThanOrEqualTo: queryLower)
            .whereField("username", isLessThanOrEqualTo: queryLower + "\u{f8ff}")
            .getDocuments()
        
        let nicknameSnapshot = try await db.collection("users")
            .whereField("nickname", isGreaterThanOrEqualTo: queryLower)
            .whereField("nickname", isLessThanOrEqualTo: queryLower + "\u{f8ff}")
            .getDocuments()
        
        let usersByUsername = usernameSnapshot.documents.compactMap { try? $0.data(as: User.self) }
        let usersByNickname = nicknameSnapshot.documents.compactMap { try? $0.data(as: User.self) }
        
        // Убираем дубликаты
        let combined = usersByUsername + usersByNickname
        return Array(Set(combined))
    }
}
