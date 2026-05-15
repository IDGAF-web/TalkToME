import SwiftUI
import FirebaseAuth

struct CreateGroupView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var vm = GroupCreationViewModel()
    @State private var showPicker = false
    
    private var currentUserId: String {
        Auth.auth().currentUser?.uid ?? ""
    }
    
    var body: some View {
        VStack(spacing: 25) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("", text: $vm.groupName, prompt: Text("Название группы").foregroundColor(.secondary))
                    .font(.system(size: 24, weight: .bold))
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 15).fill(Color(.secondarySystemBackground)))
            }
            .padding(.horizontal)
            .padding(.top, 25)
            
            VStack(alignment: .leading, spacing: 15) {
                HStack {
                    Text("Участники (\(vm.selectedUsers.count))")
                        .font(.caption).bold()
                        .foregroundColor(.secondary)
                    Spacer()
                    Button { showPicker = true } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }
                }
                
                if vm.selectedUsers.isEmpty {
                    emptyPickerPlaceholder
                } else {
                    selectedUsersHorizontalList
                }
            }
            .padding(.horizontal)
            
            Spacer()
            
            createButton
        }
        .background(Color(.systemBackground))
        .sheet(isPresented: $showPicker) {
            UserPickerView(currentUserId: currentUserId, selected: $vm.selectedUsers)
        }
    }
    
    // MARK: - Subviews
    
    private var emptyPickerPlaceholder: some View {
        Button { showPicker = true } label: {
            VStack(spacing: 8) {
                Image(systemName: "person.2.badge.plus").font(.largeTitle)
                Text("Нажмите, чтобы добавить")
            }
            .frame(maxWidth: .infinity).frame(height: 120)
            .background(RoundedRectangle(cornerRadius: 20).stroke(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [5])))
            .foregroundColor(.secondary)
        }
    }
    
    private var selectedUsersHorizontalList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 15) {
                ForEach(vm.selectedUsers) { user in
                    VStack {
                        ZStack(alignment: .topTrailing) {
                            AvatarView(urlString: user.avatarURL, name: user.username, id: user.safeId, size: 60)
                                .grayscale(1.0)
                            
                            Button {
                                withAnimation { vm.selectedUsers.removeAll { $0.id == user.id } }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .black) // Всегда контрастный крестик
                            }
                        }
                        Text(user.nickname ?? user.username)
                            .font(.system(size: 12))
                            .lineLimit(1).frame(width: 70)
                    }
                }
            }
        }
    }
    
    private var createButton: some View {
        Button {
            Task {
                try? await vm.createGroup(name: vm.groupName, members: vm.selectedUsers.compactMap { $0.id })
                dismiss()
            }
        } label: {
            HStack {
                if vm.isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text("СОЗДАТЬ ГРУППУ").kerning(1.2).bold()
                }
            }
            .frame(maxWidth: .infinity).padding()
            // В светлой теме кнопка черная, в темной — белая
            .background(vm.groupName.isEmpty || vm.selectedUsers.isEmpty ? Color.gray.opacity(0.3) : Color.primary)
            .foregroundColor(Color(.systemBackground)) // Текст внутри кнопки всегда цвета фона (контраст)
            .cornerRadius(18)
        }
        .disabled(vm.groupName.isEmpty || vm.selectedUsers.isEmpty || vm.isLoading)
        .padding(.horizontal).padding(.bottom, 20)
    }
}
