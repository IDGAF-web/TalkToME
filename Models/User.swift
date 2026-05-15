import Foundation
import FirebaseFirestore

struct User: Identifiable, Codable, Hashable {
    
    @DocumentID var id: String?

    var username: String
    var nickname: String?
    var email: String?
    var phoneNumber: String?
    var showOnlineStatus: Bool?

    var avatarURL: String?
    var bio: String?

    var isOnline: Bool = false
    var lastSeen: Date = Date()

    var createdAt: Date = Date()
    var updatedAt: Date = Date()

    var blockedUsers: [String] = []
    var contacts: [String] = []

    var safeId: String { id ?? "" }
    
    // MARK: - Init
    init(
        id: String? = nil,
        username: String,
        nickname: String? = nil,
        email: String? = nil,
        phoneNumber: String? = nil,
        avatarURL: String? = nil,
        bio: String? = nil,
        isOnline: Bool = false,
        lastSeen: Date = Date(),
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        blockedUsers: [String] = [],
        contacts: [String] = []
    ) {
        self.id = id
        self.username = username
        self.nickname = nickname
        self.email = email
        self.phoneNumber = phoneNumber
        self.avatarURL = avatarURL
        self.bio = bio
        self.isOnline = isOnline
        self.lastSeen = lastSeen
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.blockedUsers = blockedUsers
        self.contacts = contacts
    }
    
    // MARK: - Search helper
    func matches(query: String) -> Bool {
        let lowerQuery = query.lowercased()
        return username.lowercased().contains(lowerQuery) ||
               (nickname?.lowercased().contains(lowerQuery) ?? false)
    }
}
