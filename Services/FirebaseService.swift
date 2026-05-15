import Foundation
import FirebaseAuth
import FirebaseFirestore
import FirebaseDatabase

final class FirebaseService {
    
    
    // Singleton — единый экземпляр сервиса по всему приложению
    static let shared = FirebaseService()
    
    // Firestore — база для хранения пользователей и чатов
    private let firestore = Firestore.firestore()
    
    // Realtime Database — для хранения сообщений и online-статуса
    private let rtdb = Database.database().reference()
    
    // Firebase авторизация
    private let auth = Auth.auth()
    
    // Приватный init, чтобы нельзя было создать второй экземпляр
    private init() {}
}

// MARK: - Current User
extension FirebaseService {
    
    // Возвращает id текущего авторизованного пользователя
    var currentUserId: String? {
        auth.currentUser?.uid
    }
}

// MARK: - Users (Firestore)
extension FirebaseService {
    
    // Создание пользователя в Firestore
    func createUser(_ user: User) async throws {
        guard let id = user.id else { return }
        
        // Сохраняем пользователя в коллекцию "users"
        try firestore.collection("users")
            .document(id)
            .setData(from: user)
    }
    
    // Получение пользователя по id
    func fetchUser(userId: String) async throws -> User {
        // Получаем документ пользователя
        let snapshot = try await firestore
            .collection("users")
            .document(userId)
            .getDocument()
        // Преобразуем данные в модель User
        return try snapshot.data(as: User.self)
    }
    
    // Обновление данных пользователя (merge = не затирает старые поля)
    func updateUser(_ user: User) async throws {
        guard let id = user.id else { return }
        
        try firestore.collection("users")
            .document(id)
            .setData(from: user, merge: true)
    }
}

// MARK: - Chats (Firestore)
extension FirebaseService {
    
    // Создание пользователя в Firestore
    func createChat(_ chat: Chat) async throws -> String {
        
        let doc = firestore.collection("chats").document()
        var newChat = chat
        newChat.id = doc.documentID
        
        try doc.setData(from: newChat)
        
        return doc.documentID
    }
    
    
    func fetchChats(for userId: String) async throws -> [Chat] {
        
        let snapshot = try await firestore.collection("chats")
            .whereField("participantIds", arrayContains: userId)
            .getDocuments()
        
        return try snapshot.documents.map {
            try $0.data(as: Chat.self)
        }
    }
    
    
    func observeChats(
        userId: String,
        completion: @escaping ([Chat]) -> Void
    ) {
        firestore.collection("chats")
            .whereField("participantIds", arrayContains: userId)
            .addSnapshotListener { snapshot, _ in
                
                guard let docs = snapshot?.documents else { return }
                
                let chats = docs.compactMap {
                    try? $0.data(as: Chat.self)
                }
                
                completion(chats)
            }
    }
}


extension FirebaseService {
    
    func sendMessage(_ message: Message) {
        
        let messageRef = rtdb
            .child("messages")
            .child(message.chatId)
            .child(message.id)
        
        guard
            let data = try? JSONEncoder().encode(message),
            let json = try? JSONSerialization.jsonObject(with: data)
        else { return }
        
        messageRef.setValue(json)
        
        Task {
            try? await updateChatLastMessage(message)
        }
    }
}


extension FirebaseService {
    
    func observeMessages(
        chatId: String,
        completion: @escaping (Message) -> Void
    ) {
        
        let ref = rtdb.child("messages").child(chatId)
        
        ref.observe(.childAdded) { snapshot in
            
            guard let value = snapshot.value else { return }
            
            if let data = try? JSONSerialization.data(withJSONObject: value),
               let message = try? JSONDecoder().decode(Message.self, from: data) {
                
                completion(message)
            }
        }
    }
}


extension FirebaseService {
    
    func markMessageAsRead(
        chatId: String,
        messageId: String,
        userId: String
    ) {
        
        let ref = rtdb
            .child("messages")
            .child(chatId)
            .child(messageId)
            .child("readBy")
        
        ref.observeSingleEvent(of: .value) { snapshot in
            
            var readers = snapshot.value as? [String] ?? []
            
            if !readers.contains(userId) {
                readers.append(userId)
                ref.setValue(readers)
            }
        }
    }
}


extension FirebaseService {
    
    private func updateChatLastMessage(_ message: Message) async throws {
        
        let chatRef = firestore.collection("chats")
            .document(message.chatId)
        
        try await chatRef.updateData([
            "lastMessage": message.text ?? "",
            "lastMessageSenderId": message.senderId,
            "lastMessageTimestamp": Date(),
            "updatedAt": Date()
        ])
    }
}


extension FirebaseService {
    
    func setUserOnline(_ userId: String) {
        
        let statusRef = rtdb.child("presence").child(userId)
        
        statusRef.setValue(true)
        statusRef.onDisconnectSetValue(false)
    }
}
