import Foundation
import FirebaseFirestore
import Combine

@MainActor
final class UserPickerViewModel: ObservableObject {
    
    @Published var users: [User] = []
    
    private let db = Firestore.firestore()
    
    func fetchUsers(currentUserId: String) async {
        do {
            let snapshot = try await db.collection("users").getDocuments()
            
            self.users = snapshot.documents.compactMap {
                try? $0.data(as: User.self)
            }
            .filter { $0.id != currentUserId }
            
        } catch {
            print(error.localizedDescription)
        }
    }
}
