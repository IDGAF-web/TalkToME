import FirebaseDatabase
import FirebaseAuth
import Combine

final class OnlineStatusManager: ObservableObject {
    
    private let rtdb = Database.database().reference()
    
    private var currentUserId: String? {
        Auth.auth().currentUser?.uid
    }
    
    // MARK: - Онлайн
    func goOnline() {
        guard let uid = currentUserId else { return }
        let userRef = rtdb.child("users").child(uid)
        
        // Ставим онлайн
        userRef.child("isOnline").setValue(true)
        
        // Автоматически оффлайн при потере соединения
        userRef.child("isOnline").onDisconnectSetValue(false)
        userRef.child("lastSeen").onDisconnectSetValue(ServerValue.timestamp())
    }
    
    // MARK: - Оффлайн
    func goOffline() {
        guard let uid = currentUserId else { return }
        let userRef = rtdb.child("users").child(uid)
        
        // Ставим оффлайн и фиксируем время выхода
        userRef.updateChildValues([
            "isOnline": false,
            "lastSeen": ServerValue.timestamp()
        ])
    }
}
