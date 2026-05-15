import Foundation

struct Message: Identifiable, Codable, Hashable {
    
    // MARK: - Basic
    var id: String
    var chatId: String
    var senderId: String
    
    // MARK: - Content
    var text: String?
    var mediaURL: String?
    var type: MessageType
    
    // MARK: - Reply
    var replyToMessageId: String?
    
    // MARK: - Status
    var isEdited: Bool
    var isDeleted: Bool
    
    // MARK: - Read
    var readBy: [String]
    
    // MARK: - Metadata
    var timestamp: TimeInterval
    var audioBase64: String?
    
    init(
        id: String = UUID().uuidString,
        chatId: String,
        senderId: String,
        text: String? = nil,
        mediaURL: String? = nil,
        type: MessageType = .text,
        replyToMessageId: String? = nil,
        audioBase64: String? = nil,
        isEdited: Bool = false,
        isDeleted: Bool = false,
        readBy: [String] = [],
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.chatId = chatId
        self.senderId = senderId
        self.text = text
        self.mediaURL = mediaURL
        self.type = type
        self.replyToMessageId = replyToMessageId
        self.audioBase64 = audioBase64
        self.isEdited = isEdited
        self.isDeleted = isDeleted
        self.readBy = readBy
        self.timestamp = timestamp
        
    }
}
