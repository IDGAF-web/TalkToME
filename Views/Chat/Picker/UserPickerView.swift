import SwiftUI

struct UserPickerView: View {
    @StateObject private var vm = UserPickerViewModel()
    @Environment(\.dismiss) var dismiss
    
    let currentUserId: String
    @Binding var selected: [User]
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Участники")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Spacer()
                Button("Готово") { dismiss() }
                    .fontWeight(.bold)
            }
            .padding()
            .foregroundColor(.primary)

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(vm.users) { user in
                        UserSelectionRow(user: user, isSelected: selected.contains(user)) {
                            toggle(user)
                        }
                    }
                }
                .padding(.horizontal)
            }
        }
        .background(Color(.systemBackground))
        .task {
            await vm.fetchUsers(currentUserId: currentUserId)
        }
    }
    
    private func toggle(_ user: User) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            if selected.contains(user) {
                selected.removeAll { $0.id == user.id }
            } else {
                selected.append(user)
            }
        }
    }
}

struct UserSelectionRow: View {
    let user: User
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 15) {
                AvatarView(urlString: user.avatarURL, name: user.username, id: user.safeId, size: 50)
                    .grayscale(1.0)
                
                Text(user.nickname ?? user.username)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.primary)
                
                Spacer()
                
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? .primary : .secondary.opacity(0.3))
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 16).fill(Color(.secondarySystemBackground)))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? Color.primary : Color.clear, lineWidth: 1)
            )
        }
    }
}
