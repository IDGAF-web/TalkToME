import Foundation
import FirebaseFirestore

struct Chat: Identifiable, Codable, Hashable {
    
    @DocumentID var id: String?
    // MARK: Participants
    var participantIds: [String]
    
    // MARK: Chat Info
    var lastMessage: String?
    var lastMessageSenderId: String?
    var lastMessageTimestamp: Date?
    
    // MARK: Chat Settings
    var isGroup: Bool
    var chatName: String?
    var chatPhotoURL: String?
    
    // MARK: Metadata
    var createdAt: Date
    var updatedAt: Date
    
    // MARK: Unread
    var unreadCounts: [String: Int]
    
    var isOnline: Bool? = false
    var participantAvatarURL: String?
    var participantLastSeen: Date? = nil
    
    var chatDescription: String?

    // Указываем Swift, какие поля нужно ИГНОРИРОВАТЬ при чтении из Firestore
    enum CodingKeys: String, CodingKey {
        case id
        case participantIds
        case lastMessage
        case lastMessageSenderId
        case lastMessageTimestamp
        case isGroup
        case chatName
        case chatPhotoURL
        case createdAt
        case updatedAt
        case unreadCounts

    }

    init(
        id: String? = nil,
        participantIds: [String],
        lastMessage: String? = nil,
        lastMessageSenderId: String? = nil,
        lastMessageTimestamp: Date? = nil,
        isGroup: Bool = false,
        chatName: String? = nil,
        chatPhotoURL: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        unreadCounts: [String: Int] = [:]
    ) {
        self.id = id
        self.participantIds = participantIds
        self.lastMessage = lastMessage
        self.lastMessageSenderId = lastMessageSenderId
        self.lastMessageTimestamp = lastMessageTimestamp
        self.isGroup = isGroup
        self.chatName = chatName
        self.chatPhotoURL = chatPhotoURL
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.unreadCounts = unreadCounts
        self.isOnline = false
    }
}
