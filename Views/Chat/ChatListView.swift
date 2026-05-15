import SwiftUI

struct ChatListView: View {
    
    @StateObject private var viewModel = ChatListViewModel()
    @EnvironmentObject var authVM: AuthViewModel
    
    @State private var showNewChat = false
    @State private var showNewGroup = false
    @State private var showProfile = false
    @State private var searchText = ""
    
    let currentUserId: String
    
    var body: some View {
        NavigationStack {
            
            Group {
                if viewModel.isLoading {
                    ProgressView("Загрузка...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.chats.isEmpty {
                    emptyView
                } else {
                    chatList
                }
            }
            .navigationTitle("Сообщения")
            .searchable(text: $searchText, prompt: "Поиск чатов")
            .toolbar { toolbar }
            .refreshable {
                viewModel.startListeningChats()
            }
            .navigationDestination(for: Chat.self) { chat in
                if chat.isGroup {
                    ChatGroupView(chat: chat, currentUserId: currentUserId)
                } else {
                    ChatView(
                        viewModel: ChatViewModel(
                            chat: chat,
                            currentUserId: currentUserId
                        )
                    )
                }
            }

            .fullScreenCover(isPresented: $showNewChat) {
                NewChatView()
                    .environmentObject(authVM)
            }
            .sheet(isPresented: $showNewGroup) {
                NavigationStack {
                    CreateGroupView()
                }
            }
            .sheet(isPresented: $showProfile) {
                ProfileView()
                    .environmentObject(authVM)
            }
        }
    }
    
}

// MARK: - Chat List

private extension ChatListView {
    var chatList: some View {
        List {
            ForEach(filteredChats, id: \.id) { chat in
                let chatId = chat.id ?? ""
                
                NavigationLink(value: chat) {
                    ChatRow(
                        chat: chat,
                        currentUserId: currentUserId,
                        typingUsers: viewModel.typingUsersMap[chatId] ?? [],
                        userCache: viewModel.userCache
                    )
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                .onAppear {
                    // Начинаем слушать статус печати, когда строка появляется на экране
                    viewModel.observeTypingStatus(for: chatId)
                }
            }
            .onDelete(perform: deleteChat)

        }
        .listStyle(.plain)
    }
    
    private func deleteChat(at offsets: IndexSet) {
        for index in offsets {
            let chat = filteredChats[index]
            
            guard let chatId = chat.id else { continue }
            
            Task {
                await viewModel.deleteChat(chatId: chatId)
            }
        }
    }
    
    var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "message")
                .font(.system(size: 40))
                .foregroundColor(.gray)
            
            Text("Нет чатов")
                .font(.headline)
            
            Text("Начни новый диалог")
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Toolbar

private extension ChatListView {
    
    var toolbar: some ToolbarContent {
        Group {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    showProfile.toggle()
                } label: {
                    Image(systemName: "person.circle")
                }
            }
            
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button { showNewChat.toggle() } label: {
                        Label("Новый чат", systemImage: "message")
                    }
                    Button { showNewGroup.toggle() } label: {
                        Label("Создать группу", systemImage: "person.3")
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                }
            }
        }
    }
}

// MARK: - Filtering

private extension ChatListView {
    
    var filteredChats: [Chat] {
        guard !searchText.isEmpty else { return viewModel.chats }
        return viewModel.chats.filter { ($0.chatName ?? "").localizedCaseInsensitiveContains(searchText) }
    }
}


