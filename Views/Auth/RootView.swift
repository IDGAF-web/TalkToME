import SwiftUI
import FirebaseAuth

struct RootView: View {
    @EnvironmentObject var authVM: AuthViewModel
    
    var body: some View {
        Group {
          
            if authVM.isLoggedIn {
                let uid = authVM.currentUser?.id ?? Auth.auth().currentUser?.uid
                
                if let finalUid = uid {
                    ChatListView(currentUserId: finalUid)
                } else {
                    WelcomeView()
                }
            } else {
                WelcomeView()
            }
        }
        .animation(.easeInOut, value: authVM.isLoggedIn)
    }
}
