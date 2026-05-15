import Foundation
import FirebaseFirestore
import FirebaseDatabase
import FirebaseAuth
import Combine

// MARK: - ChatListViewModel

@MainActor
final class ChatListViewModel: ObservableObject {

    @Published var chats: [Chat] = []
    @Published var isLoading = false
    @Published var typingUsersMap: [String: [String]] = [:]
    @Published var userCache: [String: (name: String, isOnline: Bool, avatar: String?)] = [:]

    
    private let firestore = Firestore.firestore()
    private let rtdb = Database.database().reference()
    private var typingHandles: [String: DatabaseHandle] = [:]
    private var firestoreListener: ListenerRegistration?
    private var onlineObservers: [String: DatabaseHandle] = [:]
    private var userListeners: [String: ListenerRegistration] = [:]
    private var statusHandles: [String: DatabaseHandle] = [:]
    private let rtDb = Database.database().reference()
    private var typingObservers: [String: DatabaseHandle] = [:]
    
    private var currentUserId: String? {
        Auth.auth().currentUser?.uid
    }

    init() {
        setCurrentUserOnline()
        startListeningChats()
    }

    deinit {
        Task { @MainActor [weak self] in
            self?.removeAllObservers()
            self?.setCurrentUserOffline()
        }
    }

    // MARK: - Online Status

    private func setCurrentUserOnline() {
        guard let uid = currentUserId else { return }
        let ref = rtdb.child("users").child(uid)
        ref.child("isOnline").setValue(true)
        ref.onDisconnectSetValue(false)
        ref.onDisconnectUpdateChildValues(["lastSeen": ServerValue.timestamp()])
    }

    private func setCurrentUserOffline() {
        guard let uid = currentUserId else { return }
        let ref = rtdb.child("users").child(uid)
        ref.child("isOnline").setValue(false)
        ref.child("lastSeen").setValue(ServerValue.timestamp())
    }
    
    
    func startObservingStatuses() {
        for chat in chats {
            guard let otherUserId = chat.participantIds.first(where: { $0 != currentUserId }) else { continue }
            
            guard statusHandles[otherUserId] == nil else { continue }
            
            let statusRef = rtDb.child("users").child(otherUserId).child("isOnline")
            let handle = statusRef.observe(.value) { [weak self] _ in
                DispatchQueue.main.async {
                    self?.objectWillChange.send()
                }
            }
            statusHandles[otherUserId] = handle
        }
    }
    
    
    func observeTypingForAllChats() {
            for chat in chats {
                guard let chatId = chat.id else { continue }
                
                if let handle = typingHandles[chatId] {
                    rtDb.child("chats").child(chatId).child("typing").removeObserver(withHandle: handle)
                }
                
                let ref = rtDb.child("chats").child(chatId).child("typing")
                let handle = ref.observe(.value) { [weak self] snapshot in
                    guard let self = self else { return }
                    let dict = snapshot.value as? [String: Bool] ?? [:]
                    let typingIds = dict.filter { $0.value && $0.key != self.currentUserId }.map { $0.key }
                    
                    for id in typingIds {
                        if self.userCache[id] == nil {
                            Task { await self.fetchAndCacheUser(id) }
                        }
                    }

                    DispatchQueue.main.async {
                        self.typingUsersMap[chatId] = typingIds
                    }
                }
                typingHandles[chatId] = handle
            }
        }
    
    private func fetchAndCacheUser(_ userId: String) async {
        let name = await fetchUserName(userId)
        let avatar = await fetchUserAvatar(userId)
        let online = await fetchOnlineStatus(userId)
        
        await MainActor.run {
            self.userCache[userId] = (name, online, avatar)
            self.objectWillChange.send()
        }
    }
    
    func observeTypingStatus(for chatId: String) {
        guard typingHandles[chatId] == nil else { return }
        
        let ref = rtDb.child("chats").child(chatId).child("typing")
        typingHandles[chatId] = ref.observe(.value) { [weak self] snapshot in
            guard let self = self else { return }
            
            let dict = snapshot.value as? [String: Bool] ?? [:]
            let typingIds = dict.filter { $0.value && $0.key != self.currentUserId }.map { $0.key }
            
            for id in typingIds {
                if self.userCache[id] == nil {
                    Task { await self.fetchAndCacheUser(id) }
                }
            }

            DispatchQueue.main.async {
                self.typingUsersMap[chatId] = typingIds
            }
        }
    }
    
    func stopObservingStatuses() {
        statusHandles.forEach { userId, handle in
            rtDb.child("users").child(userId).child("isOnline").removeObserver(withHandle: handle)
        }
        statusHandles.removeAll()
    }

    // MARK: - Firestore Chats Listener
    func startListeningChats() {
        guard let uid = currentUserId else { return }
        
        firestoreListener?.remove()
        isLoading = true
        
        firestoreListener = firestore.collection("chats")
            .whereField("participantIds", arrayContains: uid)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                self.isLoading = false
                
                if let error = error {
                    print("❌ Ошибка Firestore: \(error.localizedDescription)")
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                let decodedChats = documents.compactMap { doc -> Chat? in
                    do {
                        return try doc.data(as: Chat.self)
                    } catch {
                        print("❌ Ошибка декодирования чата \(doc.documentID): \(error)")
                        return nil
                    }
                }
                
                let sortedChats = decodedChats.sorted { $0.updatedAt > $1.updatedAt }
                
                Task {
                    await self.processChats(sortedChats)
                }
            }
    }
    
    func startListeningTyping(for chatId: String) {
        let ref = rtdb.child("chats").child(chatId).child("typing")
        typingObservers[chatId] = ref.observe(.value) { snapshot in
            if let dict = snapshot.value as? [String: Bool] {
                let isTyping = dict.contains { $0.key != self.currentUserId && $0.value == true }
                
                if let index = self.chats.firstIndex(where: { $0.id == chatId }) {
                    DispatchQueue.main.async {
                    }
                }
            }
        }
    }

    // MARK: - Process Chats

    private func processChats(_ incomingChats: [Chat]) async {
        guard let currentUid = currentUserId else { return }
        var result = incomingChats
        
        for index in result.indices {
            let chat = result[index]
            
            if chat.isGroup {
                if result[index].chatName == nil || result[index].chatName!.isEmpty {
                    result[index].chatName = "Группа без названия"
                }
                continue
            }
            
            guard let otherUserId = chat.participantIds.first(where: { $0 != currentUid }) else { continue }
            
            
            observeUserChanges(otherUserId)
            
            if let cached = userCache[otherUserId] {
                result[index].chatName = cached.name
                result[index].isOnline = cached.isOnline
                result[index].participantAvatarURL = cached.avatar
            } else {
                let name = await fetchUserName(otherUserId)
                let online = await fetchOnlineStatus(otherUserId)
                let avatar = await fetchUserAvatar(otherUserId)
                
                userCache[otherUserId] = (name, online, avatar)
                result[index].chatName = name
                result[index].isOnline = online
                result[index].participantAvatarURL = avatar
            }
        }
        
        self.chats = result
    }

    // MARK: - Fetch User Info

    private func fetchUserAvatar(_ userId: String) async -> String? {
        do {
            let doc = try await firestore.collection("users").document(userId).getDocument()
            return doc.data()?["avatarURL"] as? String
        } catch { return nil }
    }

    private func fetchUserName(_ userId: String) async -> String {
        do {
            let doc = try await firestore.collection("users").document(userId).getDocument()
            return doc.data()?["username"] as? String ?? "Пользователь"
        } catch {
            return "Пользователь"
        }
    }

    private func fetchOnlineStatus(_ userId: String) async -> Bool {
        do {
            let doc = try await firestore.collection("users").document(userId).getDocument()
            return doc.data()?["isOnline"] as? Bool ?? false
        } catch { return false }
    }

    // MARK: - Observers

    private func observeUserChanges(_ userId: String) {
        observeOnlineStatus(userId)

        if userListeners[userId] == nil {
            let listener = firestore.collection("users").document(userId)
                .addSnapshotListener { [weak self] snapshot, _ in
                    guard let data = snapshot?.data() else { return }
                    let name = data["username"] as? String ?? "Пользователь"
                    let avatar = data["avatarURL"] as? String
                    self?.updateChatInfo(userId: userId, newName: name, newAvatar: avatar)
                }
            userListeners[userId] = listener
        }
    }

    private func observeOnlineStatus(_ userId: String) {
        if onlineObservers[userId] != nil { return }

        let handle = rtdb.child("users").child(userId).child("isOnline").observe(.value) { [weak self] snapshot in
            guard let self = self else { return }
            let isOnline = snapshot.value as? Bool ?? false
            
            if var cached = self.userCache[userId] {
                cached.isOnline = isOnline
                self.userCache[userId] = cached
            }

            DispatchQueue.main.async {
                for i in self.chats.indices {
                    if self.chats[i].participantIds.contains(userId) && !self.chats[i].isGroup {
                        self.chats[i].isOnline = isOnline
                    }
                }
                self.objectWillChange.send()
            }
        }

        onlineObservers[userId] = handle
    }

    private func updateChatInfo(userId: String, newName: String?, newAvatar: String?) {
        if var cached = userCache[userId] {
            if let name = newName { cached.name = name }
            if let avatar = newAvatar { cached.avatar = avatar }
            userCache[userId] = cached
        }

        for i in chats.indices {
            if chats[i].participantIds.contains(userId) && !chats[i].isGroup {
                if let name = newName { chats[i].chatName = name }
                if let avatar = newAvatar { chats[i].participantAvatarURL = avatar }
            }
        }
    }

    private func removeAllObservers() {
        firestoreListener?.remove()
        for (_, listener) in userListeners { listener.remove() }
        userListeners.removeAll()
        for (userId, handle) in onlineObservers {
            rtdb.child("users").child(userId).child("isOnline").removeObserver(withHandle: handle)
        }
        onlineObservers.removeAll()
    }

    // MARK: - Delete Chat

    func deleteChat(chatId: String) async {
        guard currentUserId != nil else { return }
        do {
            try await firestore.collection("chats").document(chatId).delete()
            let messages = try await firestore.collection("chats").document(chatId).collection("messages").getDocuments()
            for doc in messages.documents { try await doc.reference.delete() }
            chats.removeAll { $0.id == chatId }
        } catch { print(error.localizedDescription) }
    }
}
