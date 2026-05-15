import SwiftUI
import FirebaseFirestore
import FirebaseDatabase
import Combine

// MARK: - ChatViewModel

@MainActor
final class ChatViewModel: ObservableObject {

    @Published var messages: [Message] = []
    @Published var messageText = ""
    @Published var typingUsers: [String] = []
    @Published var usersDict: [String: User] = [:]
    @Published var isRecording = false
    private let audioRecorder = AudioRecorder()
    @Published var otherUserAvatarURL: String?
    @Published var isOtherUserOnline: Bool = false
    @Published var otherUserLastSeen: Date? = nil
    @Published var otherUserStatusText: String = "был недавно"
    @Published var otherUser: User?
    private var isCurrentlyTyping = false
    
    @Published var onlineUsersCount: Int = 0
    private var participantsOnlineListeners: [String: DatabaseReference] = [:]

    private var userListener: ListenerRegistration?
    private var typingTimer: Timer?
    private let db = Firestore.firestore()
    private let rtDb = Database.database().reference()

    private var firestoreListener: ListenerRegistration?
    private var typingRef: DatabaseReference?
    private var typingHandle: DatabaseHandle?
    private var statusTimer: Timer?
    private(set) var chat: Chat
    @Published var usersCache: [String: User] = [:]

    let currentUserId: String

    init(chat: Chat, currentUserId: String) {
        self.chat = chat
        self.currentUserId = currentUserId
        
        // 1. Сначала загружаем данные участников (имена, аватарки)
        fetchParticipants()
        fetchOtherUser() // если этот метод используется для личных чатов
        
        // 2. Затем запускаем прослушивание изменений
        startListeningMessages()
        startTypingListener()
        observeOtherUser()
        observeAllParticipantsOnlineStatus()
        
        // 3. Вспомогательные таймеры
        startStatusTimer()
        
    }
    
    deinit {
        firestoreListener?.remove()
        userListener?.remove()
        statusTimer?.invalidate()
        if let handle = typingHandle, let ref = typingRef { ref.removeObserver(withHandle: handle) }
    }
    
    func userForMessage(_ message: Message) -> User? {
        return usersCache[message.senderId]
    }
    
    
    
    func startVoiceRecording() {
        isRecording = true
        audioRecorder.startRecording()
    }

    func stopAndSendVoice() async {
        isRecording = false
        guard let audioData = audioRecorder.stopRecording() else { return }
        
        if audioData.count > 1_000_000 {
            print("❌ Голосовое слишком длинное")
            return
        }
        
        let base64Audio = audioData.base64EncodedString()
        await sendVoiceMessage(base64String: base64Audio)
    }

    private func sendVoiceMessage(base64String: String) async {
        guard let chatId = chat.id else { return }
        let messageId = UUID().uuidString
        let now = Timestamp(date: Date())

        let message = Message(
            id: messageId,
            chatId: chatId,
            senderId: currentUserId,
            text: "🎤 Голосовое сообщение",
            mediaURL: nil,
            type: .voice,
            replyToMessageId: nil,
            audioBase64: base64String,
            timestamp: now.dateValue().timeIntervalSince1970
        )

        do {
            try await db.collection("chats").document(chatId)
                .collection("messages").document(messageId).setData(from: message)
            
            try await db.collection("chats").document(chatId).updateData([
                "lastMessage": "🎤 Голосовое сообщение",
                "lastMessageTimestamp": now
            ])
        } catch {
            print("❌ Ошибка отправки голосового:", error)
        }
    }
    

    // В init добавь вызов новой функции
    // fetchParticipants() уже есть, дополним её

    func startOnlineParticipantsListener() {
        for userId in chat.participantIds where userId != currentUserId {
            let ref = rtDb.child("users").child(userId).child("isOnline")
            ref.observe(.value) { [weak self] snapshot in
                guard let self = self else { return }
                
                // Считаем онлайн пользователей (логика упрощена для примера)
                // Для точности лучше хранить словарь [UserId: Bool]
                self.updateOnlineCount()
            }
        }
    }
    
    func updateOnlineCount() {
        let count = participantOnlineStatuses.values.filter { $0 == true }.count
        DispatchQueue.main.async {
            self.onlineUsersCount = count
            self.objectWillChange.send()
        }
    }
    
    var headerStatusString: String {
        if !typingUsers.isEmpty {
            if chat.isGroup {
                let names = typingUsers.compactMap { userId -> String? in
                    let user = usersDict[userId] ?? usersCache[userId]
                    if let name = user?.username, !name.isEmpty {
                            return name
                        } else if let nick = user?.nickname, !nick.isEmpty {
                            return nick
                        } else {
                            return "Пользователь"
                        }
                }
                
                if names.isEmpty { return "Печатает..." }
                
                if names.count == 1 {
                    return "\(names[0]) печатает..."
                } else {
                    return "\(names[0]) и еще \(names.count - 1) печатают..."
                }
            } else {
                return "печатает..."
            }
        }
        
        if chat.isGroup {
            let totalCount = chat.participantIds.count
            let onlineCount = participantOnlineStatuses.values.filter { $0 == true }.count
            let participantsWord = getParticipantsString(count: totalCount)
            
            return onlineCount > 0 ? "\(totalCount) \(participantsWord), \(onlineCount) в сети" : "\(totalCount) \(participantsWord)"
        } else {
            return isOtherUserOnline ? "в сети" : otherUserStatusText
        }
    }
    
    private func getParticipantsString(count: Int) -> String {
        let remainder10 = count % 10
        let remainder100 = count % 100
        if remainder10 == 1 && remainder100 != 11 { return "участник" }
        if remainder10 >= 2 && remainder10 <= 4 && (remainder100 < 10 || remainder100 >= 20) { return "участника" }
        return "участников"
    }

    // Добавь вспомогательный словарь для статусов
    @Published var participantOnlineStatuses: [String: Bool] = [:]

    func observeAllParticipantsOnlineStatus() {
        for userId in chat.participantIds {
            let ref = rtDb.child("users").child(userId).child("isOnline")
            ref.observe(.value) { [weak self] snapshot in
                let isOnline = snapshot.value as? Bool ?? false
                DispatchQueue.main.async {
                    self?.participantOnlineStatuses[userId] = isOnline
                    self?.objectWillChange.send()
                }
            }
        }
    }

    // Красивая строка статуса для Хедера
    var headerStatusText: some View {
        Group {
            if !typingUsers.isEmpty {
                typingStatusString
                    .foregroundColor(.blue) // Выделяем печатающих цветом
            } else {
                onlineStatusString
                    .foregroundColor(.secondary)
            }
        }
    }

    private var onlineStatusString: Text {
        let onlineCount = participantOnlineStatuses.filter { $0.value }.count
        if onlineCount == chat.participantIds.count {
            return Text("все в сети")
        } else if onlineCount > 0 {
            return Text("\(onlineCount) в сети")
        } else {
            return Text(otherUserStatusText) // Твой старый статус, если никого нет
        }
    }

    private var typingStatusString: Text {
        let names = typingUsers.compactMap { usersDict[$0]?.username ?? usersDict[$0]?.nickname }
        
        if names.isEmpty { return Text("") }
        
        if names.count == 1 {
            return Text("\(names[0]) печатает...")
        } else if names.count == 2 {
            return Text("\(names[0]) и \(names[1]) печатают...")
        } else {
            return Text("\(names[0]) и еще \(names.count - 1) печатают...")
        }
    }
    
    func observeOtherUser() {
            guard let otherUserId = chat.participantIds.first(where: { $0 != currentUserId }) else { return }

            userListener = db.collection("users").document(otherUserId)
                .addSnapshotListener { [weak self] snapshot, _ in
                    guard let self = self, let data = snapshot?.data() else { return }
                    
                    let username = data["username"] as? String ?? "User"
                    let nickname = data["nickname"] as? String ?? ""
                    let avatarURL = data["avatarURL"] as? String
                    
                    DispatchQueue.main.async {
                        self.otherUserAvatarURL = avatarURL
                        // Исправляем: если есть nickname и он не пустой — берем его, иначе username
                        let displayName = !nickname.isEmpty ? nickname : username
                        self.chat.chatName = nickname.isEmpty ? username : username

                        self.objectWillChange.send()
                    }
                }
        

        
        rtDb.child("users").child(otherUserId).child("isOnline")
            .observe(.value) { [weak self] snapshot in
                DispatchQueue.main.async {
                    if let online = snapshot.value as? Bool {
                        self?.isOtherUserOnline = online
                        if online { self?.otherUserLastSeen = nil }
                        self?.updateOtherUserStatusText()
                    }
                }
            }

        rtDb.child("users").child(otherUserId).child("lastSeen")
            .observe(.value) { [weak self] snapshot in
                guard let ts = snapshot.value as? TimeInterval else { return }
                DispatchQueue.main.async {
                    if !(self?.isOtherUserOnline ?? false) {
                        self?.otherUserLastSeen = Date(timeIntervalSince1970: ts / 1000)
                        self?.updateOtherUserStatusText()
                    }
                }
            }
    }
    
    func fetchParticipants() {
        for userId in chat.participantIds {
            if usersDict[userId] != nil { continue }
            
            db.collection("users").document(userId).getDocument { [weak self] snapshot, _ in
                guard let self = self,
                      let data = snapshot?.data() else { return }
                
                let user = User(
                    id: userId,
                    username: data["username"] as? String ?? "User",
                    nickname: data["nickname"] as? String,
                    avatarURL: data["avatarURL"] as? String
                )
                
                DispatchQueue.main.async {
                    self.usersDict[userId] = user
                    self.objectWillChange.send()
                    
                }
            }
        }
    }


    func fetchOtherUser() {
        guard let otherUserId = chat.participantIds.first(where: { $0 != currentUserId }) else { return }

        db.collection("users").document(otherUserId).getDocument { [weak self] snapshot, _ in
            guard let self = self, let data = snapshot?.data() else { return }

            let user = User(
                id: otherUserId,
                username: data["username"] as? String ?? "User",
                nickname: data["nickname"] as? String ?? "",
                avatarURL: data["avatarURL"] as? String
            )

            DispatchQueue.main.async {
                self.otherUser = user
            }
        }
    }


    private func startStatusTimer() {
        statusTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            DispatchQueue.main.async { self?.objectWillChange.send() }
        }
    }
    
    private func updateOtherUserStatusText() {
        guard !isOtherUserOnline else {
            otherUserStatusText = "в сети"
            return
        }
        
        guard let lastSeen = otherUserLastSeen else {
            otherUserStatusText = "был(а) недавно"
            return
        }

        let interval = Date().timeIntervalSince(lastSeen)
        
        if interval < 60 {
            // Меньше минуты
            otherUserStatusText = "был(а) недавно"
        } else if interval < 3600 {
            // Меньше часа — минуты
            let minutes = Int(interval / 60)
            otherUserStatusText = "был(а) \(minutes) мин назад"
        } else if interval < 86400 {
            // Меньше суток — часы
            let hours = Int(interval / 3600)
            otherUserStatusText = "был(а) \(hours) ч назад"
        } else if interval < 2 * 86400 {
            // Больше суток, но меньше 2 дней
            otherUserStatusText = "1 день назад"
        } else if interval < 30 * 86400 {
            // Больше 2 дней, но меньше месяца — точная дата
            let formatter = DateFormatter()
            formatter.dateFormat = "d MMM yyyy" // например: 12 фев 2026
            otherUserStatusText = "был(а) \(formatter.string(from: lastSeen))"
        } else {
            // Больше месяца
            otherUserStatusText = "очень давно"
        }
    }


    
    private func formatTimeAgo(_ date: Date) -> String {
        let interval = Int(Date().timeIntervalSince(date))
        if interval < 60 {
            return "\(interval) сек. назад"
        } else if interval < 3600 {
            return "\(interval / 60) мин. назад"
        } else if interval < 86400 {
            return "\(interval / 3600) ч. назад"
        } else {
            return "\(interval / 86400) дн. назад"
        }
    }


    // MARK: - Messages

    private func startListeningMessages() {
        guard let chatId = chat.id else { return }

        firestoreListener?.remove()
        firestoreListener = db.collection("chats").document(chatId)
            .collection("messages")
            .order(by: "timestamp", descending: false)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                guard let documents = snapshot?.documents else { return }

                self.messages = documents.compactMap { try? $0.data(as: Message.self) }

                // Если пользователь открыт в чате — сбросить непрочитанные
                Task { @MainActor in
                    await self.markAsRead()
                }
            }

    }
    
    var computedStatusText: String {
        // Если массив печатающих пользователей не пуст (и это не мы)
        if !typingUsers.isEmpty {
            return "печатает..."
        } else {
            return otherUserStatusText
        }
    }

    var isTyping: Bool {
        return !typingUsers.isEmpty
    }



    func sendMessage() async {
        guard let chatId = chat.id else { return }
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        messageText = ""
        setTyping(false)
        let messageId = UUID().uuidString
        let now = Timestamp(date: Date())

        let message = Message(
            id: messageId,
            chatId: chatId,
            senderId: currentUserId,
            text: text,
            type: .text,
            timestamp: now.dateValue().timeIntervalSince1970
        )

        do {
            let chatRef = db.collection("chats").document(chatId)
            let batch = db.batch()
            let messageRef = chatRef.collection("messages").document(messageId)
            try batch.setData(from: message, forDocument: messageRef)

            // 🔹 Получаем актуальное unreadCounts с сервера
            let chatSnapshot = try await chatRef.getDocument()
            var unread = chatSnapshot.data()?["unreadCounts"] as? [String: Int] ?? [:]

            // Обновляем unread для всех участников кроме текущего
            for participant in chat.participantIds where participant != currentUserId {
                unread[participant] = (unread[participant] ?? 0) + 1
            }

            batch.updateData([
                "lastMessage": text,
                "lastMessageSenderId": currentUserId,
                "lastMessageTimestamp": now,
                "updatedAt": now,
                "unreadCounts": unread
            ], forDocument: chatRef)

            try await batch.commit()

            // Обновляем локально
            chat.unreadCounts = unread

            // RTDB триггер
            try await rtDb.child("chats").child(chatId).child("last_event")
                .setValue([
                    "msg_id": messageId,
                    "sender": currentUserId,
                    "ts": ServerValue.timestamp()
                ])
        } catch {
            print("❌ Ошибка отправки:", error.localizedDescription)
        }
    }
    
    func sendImage(_ image: UIImage) async {
        guard let chatId = chat.id else { return }
        
        do {
            // 1. Загружаем фото в ImgBB
            let imageURL = try await APIService.shared.uploadImage(image)
            
            let messageId = UUID().uuidString
            let now = Timestamp(date: Date())
            
            let message = Message(
                id: messageId,
                chatId: chatId,
                senderId: currentUserId,
                text: "",
                mediaURL: imageURL,
                type: .image,
                timestamp: now.dateValue().timeIntervalSince1970
            )
            
            let chatRef = db.collection("chats").document(chatId)
            
            let batch = db.batch()
            
            let messageRef = chatRef.collection("messages").document(messageId)
            try batch.setData(from: message, forDocument: messageRef)
            
            batch.updateData([
                "lastMessage": "📷 Фото",
                "lastMessageSenderId": currentUserId,
                "lastMessageTimestamp": now,
                "updatedAt": now
            ], forDocument: chatRef)
            
            try await batch.commit()
            
        } catch {
            print("❌ Ошибка отправки фото:", error)
        }
    }



    // MARK: - Typing

    private func startTypingListener() {
        guard let chatId = chat.id else { return }
        typingRef = rtDb.child("chats").child(chatId).child("typing")
        typingHandle = typingRef?.observe(.value, with: { [weak self] snapshot in
            guard let self = self else { return }
            guard let dict = snapshot.value as? [String: Bool] else {
                self.typingUsers = []
                return
            }
            self.typingUsers = dict.filter { $0.value && $0.key != self.currentUserId }.map { $0.key }
        })
    }

    func setTyping(_ isTyping: Bool) {
        guard let chatId = chat.id else { return }
        
        // Предотвращаем лишние сетевые запросы
        guard isTyping != isCurrentlyTyping else { return }
        self.isCurrentlyTyping = isTyping

        rtDb.child("chats").child(chatId).child("typing").child(currentUserId).setValue(isTyping)
        
        if isTyping {
            typingTimer?.invalidate()
            typingTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: false) { [weak self] _ in
                Task { @MainActor in
                    self?.setTyping(false)
                }
            }
        }
    }
    // MARK: - Mark Read

    @MainActor
    func markAsRead() async {
        guard let chatId = chat.id else { return }

        do {
            let chatRef = db.collection("chats").document(chatId)
            let chatSnapshot = try await chatRef.getDocument()
            var unread = chatSnapshot.data()?["unreadCounts"] as? [String: Int] ?? [:]

            if (unread[currentUserId] ?? 0) == 0 { return }

            unread[currentUserId] = 0
            try await chatRef.updateData([
                "unreadCounts": unread
            ])
            
            // Обновляем локально
            chat.unreadCounts = unread
        } catch {
            print("❌ Ошибка сброса непрочитанных сообщений:", error.localizedDescription)
        }
    }



}
