import SwiftUI

struct WelcomeView: View {
    
    @State private var showLogin = false
    @State private var showRegister = false
    @State private var isAnimating = false
    
    @Namespace private var welcomeNamespace
    
    var body: some View {
        NavigationStack {
            ZStack {
                // MARK: - Background
                Color(.systemBackground).ignoresSafeArea()
                
                Circle()
                    .fill(LinearGradient(colors: [.blue.opacity(0.1), .clear], startPoint: .top, endPoint: .bottom))
                    .frame(width: 400, height: 400)
                    .offset(x: 100, y: -300)
                
                Circle()
                    .fill(LinearGradient(colors: [.purple.opacity(0.05), .clear], startPoint: .bottom, endPoint: .top))
                    .frame(width: 300, height: 300)
                    .offset(x: -150, y: 300)
                
                VStack(spacing: 0) {
                    
                    Spacer()
                    
                    // MARK: - Logo / Title Section
                    VStack(spacing: 24) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 35, style: .continuous)
                                .fill(.ultraThinMaterial)
                                .frame(width: 140, height: 140)
                                .matchedGeometryEffect(id: "logo_background", in: welcomeNamespace)
                                .shadow(color: .black.opacity(0.1), radius: 20, x: 0, y: 10)
                            
                            Image(systemName: "bubble.left.and.bubble.right.fill")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 70, height: 70)
                                .matchedGeometryEffect(id: "logo_icon", in: welcomeNamespace)
                                .foregroundStyle(
                                    LinearGradient(colors: [.black, .gray], startPoint: .topLeading, endPoint: .bottomTrailing)
                                )
                        }
                        .scaleEffect(isAnimating ? 1.0 : 0.7)
                        .opacity(isAnimating ? 1.0 : 0.0)
                        
                        VStack(spacing: 12) {
                            Text("TalkToME")
                                .font(.system(size: 42, weight: .black, design: .rounded))
                                .tracking(-1)
                                .matchedGeometryEffect(id: "app_title", in: welcomeNamespace)
                            
                            Text("Твой мир. Твои правила. Твое общение.")
                                .font(.system(size: 17, weight: .medium))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 40)
                        }
                        .offset(y: isAnimating ? 0 : 20)
                        .opacity(isAnimating ? 1.0 : 0.0)
                    }
                    
                    Spacer()
                    
                    // MARK: - Buttons Section
                    VStack(spacing: 16) {
                        Button(action: { showLogin = true }) {
                            Text("Войти в аккаунт")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 64)
                                .background(.black)
                                .cornerRadius(22)
                                .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 8)
                        }
                        
                        Button(action: { showRegister = true }) {
                            Text("Регистрация")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 64)
                                .background(
                                    RoundedRectangle(cornerRadius: 22)
                                        .stroke(Color.black.opacity(0.1), lineWidth: 1.5)
                                        .background(Color.white.opacity(0.5))
                                )
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.bottom, 50)
                    .offset(y: isAnimating ? 0 : 50)
                    .opacity(isAnimating ? 1.0 : 0.0)
                }
            }
            .navigationDestination(isPresented: $showLogin) {
                LoginView(showRegisterView: $showRegister)
            }
            .navigationDestination(isPresented: $showRegister) {
                RegisterView(showLoginView: $showLogin)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.7)) {
                isAnimating = true
            }
        }
    }
}// MARK: - Preview
struct WelcomeView_Previews: PreviewProvider {
    static var previews: some View {
        WelcomeView()
    }
}
