import Foundation
import FirebaseFirestore
import FirebaseAuth
import Combine
import FirebaseDatabase

@MainActor
final class GroupCreationViewModel: ObservableObject {
    
    @Published var groupName = ""
    @Published var selectedUsers: [User] = []
    @Published var isLoading = false
    
    private let db = Firestore.firestore()
    
    func createGroup(name: String, members: [String]) async throws {
        guard let currentUserId = Auth.auth().currentUser?.uid else { return }
        
        isLoading = true
        defer { isLoading = false }

        let chatRef = db.collection("chats").document()
        let chatId = chatRef.documentID

        var allMembers = members
        if !allMembers.contains(currentUserId) {
            allMembers.append(currentUserId)
        }

        let data: [String: Any] = [
            "id": chatId,
            "chatName": name,
            "isGroup": true,
            "participantIds": allMembers,
            "updatedAt": FieldValue.serverTimestamp(),
            "createdAt": FieldValue.serverTimestamp(),
            "lastMessage": "Группа создана",
            "unreadCounts": [:]
        ]

        try await chatRef.setData(data)
    }
}
