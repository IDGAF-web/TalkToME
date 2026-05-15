import SwiftUI
import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import AuthenticationServices
import CryptoKit
import Combine
import FirebaseFirestore
import FirebaseDatabase

enum AuthError: LocalizedError {
    case missingClientID
    case noRootViewController
    case missingIDToken
    case invalidNonce
    case missingAppleToken

    var errorDescription: String? {
        switch self {
        case .missingClientID: return "Firebase Client ID не найден"
        case .noRootViewController: return "Не удалось получить rootViewController"
        case .missingIDToken: return "ID Token отсутствует"
        case .invalidNonce: return "Ошибка nonce"
        case .missingAppleToken: return "Apple ID Token отсутствует"
        }
    }
}

@MainActor
final class AuthViewModel: ObservableObject {

    @Published var currentUser: User?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var isLoggedIn = false
    private let rtdb = Database.database().reference()

    var currentNonce: String?

    init() {
        let authUser = Auth.auth().currentUser
        self.isLoggedIn = authUser != nil
        
        if let uid = authUser?.uid {
            Task {
                await fetchInitialUser(uid: uid)
            }
        }
    }

    private func fetchInitialUser(uid: String) async {
            do {
                let fetchedUser = try await UserService.shared.fetchCurrentUser()
                self.currentUser = fetchedUser
                print("✅ Пользователь загружен: \(fetchedUser.id ?? "no id")")
                
            } catch {
                print("❌ Ошибка начальной загрузки: \(error.localizedDescription)")
                self.currentUser = User(id: uid, username: "Загрузка...", isOnline: true)
            }
        }

    // MARK: - Email / Password
    func registerWithEmail(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            try await UserService.shared.createUserIfNeeded(authUser: result.user)
            self.currentUser = try await UserService.shared.fetchCurrentUser()
            
            if self.currentUser?.id == nil {
                self.currentUser?.id = result.user.uid
            }
            
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    

    func signInWithEmail(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            try await UserService.shared.createUserIfNeeded(authUser: result.user)
            self.currentUser = try await UserService.shared.fetchCurrentUser()
            
            if self.currentUser?.id == nil {
                self.currentUser?.id = result.user.uid
            }
            
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    // MARK: - Phone
    func signInWithPhone(phoneNumber: String, verificationCode: String? = nil, verificationID: String? = nil) async {
        isLoading = true
        errorMessage = nil

        do {
            if let code = verificationCode, let vid = verificationID {
                let credential = PhoneAuthProvider.provider().credential(
                    withVerificationID: vid,
                    verificationCode: code
                )
                let result = try await Auth.auth().signIn(with: credential)
                try await UserService.shared.createUserIfNeeded(authUser: result.user)
                self.currentUser = try await UserService.shared.fetchCurrentUser()
                
                if self.currentUser?.id == nil { self.currentUser?.id = result.user.uid }
                
                isLoggedIn = true
            } else {
                PhoneAuthProvider.provider().verifyPhoneNumber(phoneNumber, uiDelegate: nil) { verificationID, error in
                    Task { @MainActor in
                        if let error = error {
                            self.errorMessage = error.localizedDescription
                        } else {
                            self.errorMessage = "Код отправлен"
                        }
                        self.isLoading = false
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    // MARK: - Google Sign-In
    func signInWithGoogle() async {
        isLoading = true
        errorMessage = nil

        guard let clientID = FirebaseApp.app()?.options.clientID else {
            errorMessage = AuthError.missingClientID.errorDescription
            isLoading = false
            return
        }

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)

        guard
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
            let rootVC = scene.windows.first?.rootViewController
        else {
            errorMessage = AuthError.noRootViewController.errorDescription
            isLoading = false
            return
        }

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootVC)
            guard let idToken = result.user.idToken?.tokenString else {
                throw AuthError.missingIDToken
            }

            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: result.user.accessToken.tokenString
            )

            let authResult = try await Auth.auth().signIn(with: credential)
            try await UserService.shared.createUserIfNeeded(authUser: authResult.user)
            self.currentUser = try await UserService.shared.fetchCurrentUser()
            
            if self.currentUser?.id == nil { self.currentUser?.id = authResult.user.uid }
            
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
    

    

    // MARK: - Sign Out
    func signOut() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        
        // 1. Сначала меняем статус в базе на offline
        try? await rtdb.child("users").child(uid).child("isOnline").setValue(false)
        
        // 2. Затем выходим из системы
        do {
            try Auth.auth().signOut()
            currentUser = nil
            isLoggedIn = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Nonce (Apple) Helpers
    func randomNonceString(length: Int = 32) -> String {
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""
        var remainingLength = length

        while remainingLength > 0 {
            let randoms: [UInt8] = (0..<16).map { _ in
                var random: UInt8 = 0
                SecRandomCopyBytes(kSecRandomDefault, 1, &random)
                return random
            }
            randoms.forEach { random in
                if remainingLength == 0 { return }
                if random < charset.count {
                    result.append(charset[Int(random)])
                    remainingLength -= 1
                }
            }
        }
        return result
    }
    
    func updateUserProfile(
        username: String,
        nickname: String,
        phone: String,
        bio: String,
        showOnline: Bool,
        newImage: UIImage? = nil
    ) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        
        var finalAvatarURL = self.currentUser?.avatarURL

        do {
            if let image = newImage {
                print("🚀 Загрузка фото на ImgBB...")
                let uploadedURL = try await APIService.shared.uploadImage(image)
                finalAvatarURL = uploadedURL
                print("✅ Фото загружено: \(uploadedURL)")
            }

            let data: [String: Any] = [
                "username": username,
                "nickname": nickname,
                "phoneNumber": phone,
                "bio": bio,
                "showOnlineStatus": showOnline,
                "avatarURL": finalAvatarURL as Any,
                "updatedAt": Timestamp(date: Date())
            ]
            
            try await Firestore.firestore().collection("users").document(uid).setData(data, merge: true)
            
            await MainActor.run {
                self.currentUser?.username = username
                self.currentUser?.nickname = nickname
                self.currentUser?.phoneNumber = phone
                self.currentUser?.bio = bio
                self.currentUser?.showOnlineStatus = showOnline
                self.currentUser?.avatarURL = finalAvatarURL
            }
            
        } catch {
            print("❌ Ошибка обновления: \(error.localizedDescription)")
        }
    }

    func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashed = SHA256.hash(data: inputData)
        return hashed.map { String(format: "%02x", $0) }.joined()
    }
}
