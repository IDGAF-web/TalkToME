import SwiftUI

struct RegisterView: View {
    @EnvironmentObject var authVM: AuthViewModel
    @Environment(\.dismiss) var dismiss
    @Binding var showLoginView: Bool
    
    
    enum RegistrationMethod { case email, phone }
    
    @State private var registrationMethod: RegistrationMethod = .email
    @State private var username = ""
    @State private var nickname = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var password = ""
    
    @State private var isAnimating = false
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // MARK: - Background
            LinearGradient(colors: [Color(.systemBackground), Color(.systemGray6)],
                           startPoint: .topLeading,
                           endPoint: .bottomTrailing)
                .ignoresSafeArea()
            
            ScrollView(showsIndicators: false) {
                VStack(spacing: 32) {
                    
                    // MARK: - Header
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(.black)
                                .frame(width: 90, height: 90)
                                .shadow(color: .black.opacity(0.2), radius: 15, x: 0, y: 10)
                            
                            Image(systemName: "plus.bubble.fill")
                                .font(.system(size: 40))
                                .foregroundColor(.white)
                        }
                        .scaleEffect(isAnimating ? 1.0 : 0.8)
                        .padding(.top, 60)
                        
                        Text("Создать аккаунт")
                            .font(.system(size: 32, weight: .black, design: .rounded))
                    }
                    .opacity(isAnimating ? 1 : 0)
                    .offset(y: isAnimating ? 0 : -20)
                    
                    // MARK: - Form Section
                    VStack(spacing: 24) {
                        Picker("Метод регистрации", selection: $registrationMethod) {
                            Text("Email").tag(RegistrationMethod.email)
                            Text("Телефон").tag(RegistrationMethod.phone)
                        }
                        .pickerStyle(.segmented)
                        
                        VStack(spacing: 14) {
                            ModernInput(image: "person.fill", title: "Имя пользователя", text: $username)
                            ModernInput(image: "at", title: "Никнейм", text: $nickname)
                            
                            if registrationMethod == .email {
                                ModernInput(image: "envelope.fill", title: "Ваш Email", text: $email)
                                    .keyboardType(.emailAddress)
                                    .transition(.opacity)
                            } else {
                                ModernInput(image: "phone.fill", title: "Номер телефона", text: $phone)
                                    .keyboardType(.phonePad)
                                    .transition(.opacity)
                            }
                            
                            ModernInput(image: "lock.fill", title: "Пароль", text: $password, isSecure: true)
                        }
                    }
                    .padding(.horizontal, 24)
                    .opacity(isAnimating ? 1 : 0)
                    .offset(y: isAnimating ? 0 : 30)
                    
                    // MARK: - Action Buttons
                    VStack(spacing: 16) {
                        mainActionButton
                        googleButton
                    }
                    .padding(.horizontal, 24)
                    .opacity(isAnimating ? 1 : 0)
                    .offset(y: isAnimating ? 0 : 50)
                    
                    footerLink
                        .opacity(isAnimating ? 1 : 0)
                }
            }
            
            backButton
                .padding(.leading, 20)
                .padding(.top, 10)
                .opacity(isAnimating ? 1 : 0)
        }
        .navigationBarHidden(true)
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                isAnimating = true
            }
        }
    }
}

// MARK: - Subviews (Вспомогательные вью)
extension RegisterView {
    private var backButton: some View {
        Button(action: { dismiss() }) {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.black)
                .padding(12)
                .background(Circle().fill(.white).shadow(radius: 4))
        }
    }
    
    private var mainActionButton: some View {
            Button(action: {
                Task {
                    if registrationMethod == .email {
                        await authVM.registerWithEmail(email: email, password: password)
                    } else {
                        // Если добавишь регистрацию по телефону в AuthViewModel:
                        // await authVM.registerWithPhone(phoneNumber: phone)
                    }
                }
            }) {
                Group {
                    if authVM.isLoading {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Зарегистрироваться")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(isFormValid ? Color.black : Color.gray.opacity(0.3))
                .cornerRadius(20)
            }
            .disabled(!isFormValid || authVM.isLoading)
        }
    
    private var googleButton: some View {
            Button(action: {
                Task { await authVM.signInWithGoogle() }
            }) {
                HStack {
                    if authVM.isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: "g.circle.fill")
                        Text("Регистрация через Google").fontWeight(.semibold)
                    }
                }
                .foregroundColor(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(Color.white)
                .cornerRadius(20)
                .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color(.systemGray4), lineWidth: 0.5))
            }
            .disabled(authVM.isLoading)
        }
    
    private var footerLink: some View {
        Button(action: {
            dismiss() // Закрываем регистрацию
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                showLoginView = true
            }
        }) {
            HStack(spacing: 4) {
                Text("Уже есть аккаунт?").foregroundColor(.secondary)
                Text("Войти").foregroundColor(.black).bold()
            }
        }
        .padding(.bottom, 30)
    }
    
    var isFormValid: Bool {
        let contactValid = registrationMethod == .email ? !email.isEmpty : !phone.isEmpty
        return !username.isEmpty && password.count >= 6 && contactValid
    }
}

// Превью больше не требует Namespace
struct RegisterView_Previews: PreviewProvider {
    static var previews: some View {
        RegisterView(showLoginView: .constant(false))
            .environmentObject(AuthViewModel())
    }
}
