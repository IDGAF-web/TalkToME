import SwiftUI
import PhotosUI

struct ProfileView: View {
    // MARK: - Environment
    @EnvironmentObject var authVM: AuthViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var themeManager: ThemeManager

    // MARK: - UI State
    @State private var isEditing = false
    @State private var showSavedToast = false
    @State private var showLogoutConfirm = false
    
    // Theme animation state
    @State private var themeFade: Double = 0

    // Editable fields
    @State private var username = ""
    @State private var nickname = ""
    @State private var phoneNumber = ""
    @State private var bio = ""
    @State private var showOnlineStatus = true
    
    // Photo Picker
    @State private var selectedItem: PhotosPickerItem?
    @State private var selectedImageData: Data?

    @FocusState private var focusedField: Field?
    enum Field { case username, nickname, phone, bio }

    // MARK: - Body
    var body: some View {
        ZStack {
            NavigationStack {
                content
                    .navigationTitle("Профиль")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button("Закрыть") { dismiss() }
                        }
                        ToolbarItem(placement: .navigationBarTrailing) {
                            editButton
                        }
                    }
            }
            .preferredColorScheme(themeManager.isDark ? .dark : .light)

            // Theme transition overlay
            themeOverlay
            
            // Saved Toast
            if showSavedToast {
                toastView
            }
        }
        .onAppear(perform: loadCurrentData)
        .onChange(of: selectedItem) { _, newItem in
            Task {
                if let item = newItem {
                    // Используем loadTransferable с обработкой ошибок
                    do {
                        if let data = try await item.loadTransferable(type: Data.self) {
                            // Важно: проверяем, что данные не пустые
                            if !data.isEmpty {
                                await MainActor.run {
                                    self.selectedImageData = data
                                }
                            }
                        }
                    } catch {
                        print("❌ Ошибка PhotosPicker: \(error)")
                        // Если Data не грузится, пробуем UIImage напрямую
                        if let representation = try? await item.loadTransferable(type: Data.self) {
                             await MainActor.run { self.selectedImageData = representation }
                        }
                    }
                }
            }
        }
        .confirmationDialog("Выйти из аккаунта?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("Выйти", role: .destructive) {
                Task { await authVM.signOut() }
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    // MARK: - Content
    private var content: some View {
        List {
            // SECTION: Avatar
            Section {
                VStack(spacing: 16) {
                    avatarSection
                    
                    if !isEditing {
                        VStack(spacing: 4) {
                            Text(authVM.currentUser?.username ?? "Без имени")
                                .font(.title3.bold())
                            Text(authVM.currentUser?.email ?? "")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            // SECTION: Bio
            Section("О себе") {
                if isEditing {
                    TextField("Расскажите о себе", text: $bio, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($focusedField, equals: .bio)
                } else {
                    Text(authVM.currentUser?.bio ?? "Статус не установлен")
                        .foregroundColor(authVM.currentUser?.bio == nil ? .secondary : .primary)
                        .font(.subheadline)
                }
            }

            // SECTION: Personal Data
            Section("Личные данные") {
                if isEditing {
                    EditRow(label: "Имя", text: $username, icon: "person.fill")
                        .focused($focusedField, equals: .username)
                    EditRow(label: "Никнейм", text: $nickname, icon: "at", prefix: "@")
                        .focused($focusedField, equals: .nickname)
                    EditRow(label: "Телефон", text: $phoneNumber, icon: "phone.fill", placeholder: "Не указан")
                        .keyboardType(.phonePad)
                        .focused($focusedField, equals: .phone)
                } else {
                    InfoRowNew(label: "Имя", value: authVM.currentUser?.username ?? "-", icon: "person.fill")
                    InfoRowNew(label: "Никнейм", value: "@\(authVM.currentUser?.nickname ?? "")", icon: "at")
                    InfoRowNew(label: "Телефон", value: authVM.currentUser?.phoneNumber ?? "Не указан", icon: "phone.fill")
                }
            }

            // SECTION: Privacy & Settings
            Section("Настройки") {
                Toggle(isOn: $showOnlineStatus) {
                    VStack(alignment: .leading) {
                        Text("Кто видит, что я в сети")
                        Text(showOnlineStatus ? "Все пользователи" : "Никто")
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                .disabled(isEditing) // Не меняем во время редактирования полей
                .onChange(of: showOnlineStatus) { if !isEditing { saveToDB() } }

                HStack {
                    Label("Темная тема", systemImage: themeManager.isDark ? "moon.fill" : "sun.max.fill")
                        .foregroundColor(themeManager.isDark ? .purple : .orange)
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { themeManager.isDark },
                        set: { animateThemeChange(to: $0) }
                    )).labelsHidden()
                }
            }

            // SECTION: Registration Date
            if let createdAt = authVM.currentUser?.createdAt {
                Section {
                    HStack {
                        Spacer()
                        Text("На связи с \(createdAt.formatted(date: .long, time: .omitted))")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)
            }

            // SECTION: Logout
            Section {
                Button(role: .destructive) {
                    showLogoutConfirm = true
                } label: {
                    Label("Выйти из аккаунта", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
    }

    // MARK: - Subviews
    private var avatarSection: some View {
        PhotosPicker(selection: $selectedItem, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                if let data = selectedImageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                } else {
                    AvatarView(
                        urlString: authVM.currentUser?.avatarURL,
                        name: authVM.currentUser?.username ?? "?",
                        id: authVM.currentUser?.id ?? "guest",
                        size: 100
                    )
                }
                
                if isEditing {
                    Image(systemName: "camera.circle.fill")
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 30))
                        .background(Circle().fill(Color(.systemBackground)))
                        .offset(x: 4, y: 4)
                }
            }
            .scaleEffect(isEditing ? 1.05 : 1)
            .animation(.spring(), value: isEditing)
        }
        .disabled(!isEditing)
    }

    private var editButton: some View {
        Button(isEditing ? "Готово" : "Изм.") {
            if isEditing {
                saveToDB()
                withAnimation(.spring(response: 0.4)) { isEditing = false }
            } else {
                loadCurrentData()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.spring(response: 0.4)) { isEditing = true }
                }
            }
        }
        .fontWeight(.bold)
        .disabled(isEditing && username.isEmpty)
    }

    private var themeOverlay: some View {
        Rectangle()
            .fill(themeManager.isDark ? Color.black : Color.white)
            .opacity(themeFade)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .blur(radius: themeFade > 0 ? 20 : 0)
    }

    private var toastView: some View {
        VStack {
            Spacer()
            Text("Изменения сохранены")
                .font(.subheadline.bold())
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
                .clipShape(Capsule())
                .shadow(radius: 10)
                .padding(.bottom, 32)
        }
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .zIndex(2)
    }

    // MARK: - Logic
    private func loadCurrentData() {
        let user = authVM.currentUser
        username = user?.username ?? ""
        nickname = user?.nickname ?? ""
        phoneNumber = user?.phoneNumber ?? ""
        bio = user?.bio ?? ""
        showOnlineStatus = user?.showOnlineStatus ?? true
    }

    private func saveToDB() {
        focusedField = nil
        
        // Конвертируем Data из PhotosPicker в UIImage
        var imageToUpload: UIImage? = nil
        if let data = selectedImageData {
            imageToUpload = UIImage(data: data)
        }

        Task {
            await authVM.updateUserProfile(
                username: username,
                nickname: nickname,
                phone: phoneNumber,
                bio: bio,
                showOnline: showOnlineStatus,
                newImage: imageToUpload // Передаем картинку сюда
            )
            
            await MainActor.run {
                selectedImageData = nil // Очищаем временный буфер
                withAnimation { showSavedToast = true }
            }
        }
    }

    private func animateThemeChange(to newValue: Bool) {
        Task { @MainActor in
            withAnimation(.easeInOut(duration: 0.3)) { themeFade = 1 }
            try? await Task.sleep(nanoseconds: 200_000_000)
            UIView.performWithoutAnimation { themeManager.isDark = newValue }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeInOut(duration: 0.4)) { themeFade = 0 }
        }
    }
}

struct InfoRowNew: View {
    let label: String
    let value: String
    let icon: String

    var body: some View {
        HStack {
            Label(label, systemImage: icon)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }
}


struct EditRow: View {
    let label: String
    @Binding var text: String
    let icon: String
    var prefix: String = ""
    var placeholder: String = ""

    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)

            Text(label)
            
            Spacer()

            HStack(spacing: 2) {
                if !prefix.isEmpty {
                    Text(prefix).foregroundColor(.secondary)
                }
                TextField(placeholder, text: $text)
                    .multilineTextAlignment(.trailing)
                    .frame(minWidth: 100)
                    .autocorrectionDisabled() // Убирает лаг проверки орфографии при появлении
            }
        }
        .contentShape(Rectangle())
    }
}
