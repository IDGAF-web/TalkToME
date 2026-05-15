import SwiftUI

struct ChatGroupView: View {
    let chat: Chat
    let currentUserId: String
    @FocusState private var isFocused: Bool
    @StateObject private var viewModel: ChatViewModel // Твой существующий вьюмодель
    @State private var messageText = ""
    @State private var showDetails = false
    
    init(chat: Chat, currentUserId: String) {
        self.chat = chat
        self.currentUserId = currentUserId
        _viewModel = StateObject(wrappedValue: ChatViewModel(chat: chat, currentUserId: currentUserId))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubbleGroup(
                                message: message,
                                isCurrentUser: message.senderId == currentUserId,
                                sender: viewModel.usersDict[message.senderId]
                            )
                        }

                    }
                    .padding()
                }
                .onChange(of: viewModel.messages.count) { oldCount, newCount in // Исправленный синтаксис для iOS 17+
                    if let lastId = viewModel.messages.last?.id {
                        withAnimation { proxy.scrollTo(lastId, anchor: .bottom) }
                    }
                }
            }
            
            inputField
        }
        .onChange(of: viewModel.messageText) { oldValue, newValue in
            if !newValue.isEmpty {
                viewModel.setTyping(true)
            } else {
                viewModel.setTyping(false)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    showDetails = true
                } label: {
                    VStack(spacing: 2) {
                        Text(chat.chatName ?? "Группа")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundColor(.primary)
                        
                        Text(viewModel.headerStatusString)
                            .font(.system(size: 12))
                            .foregroundColor(!viewModel.typingUsers.isEmpty ? .blue : .secondary)
                            .id(viewModel.headerStatusString) // Добавьте это для надежного обновления
                            .animation(.easeInOut(duration: 0.2), value: viewModel.typingUsers)
                    }
                }
            }
        }
        .sheet(isPresented: $showDetails) {
            ChatGroupDetailView(chat: chat)
        }
    }
    
    private var inputField: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                Button { /* Action */ } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 26))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundColor(.gray)
                }
                .padding(.bottom, 4)
                
                HStack(alignment: .bottom) {
                    TextField("Сообщение", text: $viewModel.messageText, axis: .vertical)
                        .font(.system(size: 16))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .focused($isFocused)
                    
                    if viewModel.messageText.isEmpty {
                        Button {
                            // Оставляем пустым, так как используем жесты ниже
                        } label: {
                            Image(systemName: viewModel.isRecording ? "stop.circle.fill" : "mic.fill")
                                .font(.system(size: 22))
                                .foregroundColor(viewModel.isRecording ? .red : .blue) // .red когда пишем
                                .padding(.bottom, 8)
                                .padding(.trailing, 10)
                                .scaleEffect(viewModel.isRecording ? 1.3 : 1.0)
                                .animation(.spring(), value: viewModel.isRecording)
                        }
                        // Используем один комбинированный жест для стабильности
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { _ in
                                    if !viewModel.isRecording {
                                        viewModel.startVoiceRecording()
                                    }
                                }
                                .onEnded { _ in
                                    Task {
                                        await viewModel.stopAndSendVoice()
                                    }
                                }
                            
                            
                        )
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color(.systemBackground).opacity(0.8))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                )
                
                if !viewModel.messageText.isEmpty {
                    Button {
                        Task { await viewModel.sendMessage() }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(Color.blue)
                                .frame(width: 36, height: 36)
                            Image(systemName: "arrow.up")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)
        }
    }
    
    private func scrollToBottom(proxy: ScrollViewProxy) {
        guard let lastId = viewModel.messages.last?.id else { return }
        withAnimation(.interpolatingSpring(stiffness: 150, damping: 15)) {
            proxy.scrollTo(lastId, anchor: .bottom)
        }
    }
}

