import SwiftUI

struct LoginView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @Binding var showRegisterView: Bool
    
    @State private var emailOrPhone = ""
    @State private var password = ""
    @State private var isAnimating = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                // MARK: - Background (Градиент вместо скучного серого)
                LinearGradient(colors: [Color(.systemBackground), Color(.systemGray6)],
                               startPoint: .topLeading,
                               endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                
                Circle()
                    .fill(Color.blue.opacity(0.05))
                    .frame(width: 400, height: 400)
                    .offset(x: 150, y: -350)
                
                VStack(spacing: 32) {
                    
                    // MARK: - Logo Section
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(.black)
                                .frame(width: 100, height: 100)
                                .shadow(color: .black.opacity(0.2), radius: 15, x: 0, y: 10)
                            
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 50, height: 50)
                                .foregroundColor(.white)
                        }
                        .scaleEffect(isAnimating ? 1.0 : 0.8)
                        .opacity(isAnimating ? 1.0 : 0.0)
                        
                        VStack(spacing: 8) {
                            Text("С возвращением")
                                .font(.system(size: 34, weight: .black, design: .rounded))
                                .tracking(-0.5)
                            
                            Text("Общайтесь без границ и преград")
                                .font(.system(size: 16, weight: .regular))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 40)
                    
                    // MARK: - Input Fields
                    VStack(spacing: 16) {
                        ModernInput(image: "envelope.fill", title: "Email или Телефон", text: $emailOrPhone)
                        ModernInput(image: "lock.fill", title: "Пароль", text: $password, isSecure: true)
                        
                        Button(action: { /* Забыли пароль? */ }) {
                            Text("Забыли пароль?")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.gray)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                        .padding(.trailing, 8)
                    }
                    .padding(.horizontal, 24)
                    
                    // MARK: - Action Buttons
                    VStack(spacing: 16) {
                        Button(action: {
                            Task {
                                if emailOrPhone.contains("@") {
                                    await authVM.signInWithEmail(email: emailOrPhone, password: password)
                                } else {
                                    await authVM.signInWithPhone(phoneNumber: emailOrPhone)
                                }
                            }
                        }) {
                            Text("Войти")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 60)
                                .background(.black)
                                .cornerRadius(20)
                                .shadow(color: .black.opacity(0.25), radius: 10, x: 0, y: 8)
                        }
                        
                        // Google Login
                        Button(action: { Task { await authVM.signInWithGoogle() } }) {
                            HStack {
                                Image(systemName: "g.circle.fill")
                                    .font(.title3)
                                Text("Продолжить с Google")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 60)
                            .background(Color.white)
                            .cornerRadius(20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(Color(.systemGray4), lineWidth: 0.5)
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                    
                    Spacer()
                    
                    // MARK: - Footer
                    Button(action: { showRegisterView = true }) {
                        HStack(spacing: 4) {
                            Text("Впервые здесь?")
                                .foregroundColor(.secondary)
                            Text("Создать аккаунт")
                                .foregroundColor(.black)
                                .fontWeight(.bold)
                        }
                        .font(.system(size: 15))
                    }
                    .padding(.bottom, 20)
                }
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                isAnimating = true
            }
        }
    }
}



struct LoginView_Previews: PreviewProvider {
    @State static var showRegister = false
    static var previews: some View {
        LoginView(showRegisterView: $showRegister)
            .environmentObject(AuthViewModel())
    }
}
