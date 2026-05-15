import SwiftUI

struct ChatView: View {
    @StateObject var viewModel: ChatViewModel
    @Environment(\.dismiss) var dismiss
    @FocusState private var isFocused: Bool
    @State private var showImagePicker = false

    var body: some View {
        ZStack {
            Color(.systemGroupedBackground).ignoresSafeArea()
            
            VStack(spacing: 0) {
                messagesScrollView
                messageInputBar
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarRole(.editor)
        .toolbar {
            ToolbarItem(placement: .principal) {
                chatHeader
            }
        }
        
    }
    
    
    // MARK: - Основной список сообщений
    private var messagesScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        MessageBubble(
                            message: message,
                            isCurrentUser: message.senderId == viewModel.currentUserId,
                            sender: viewModel.usersDict[message.senderId]
                        )
                        .id(message.id)
                    }
                    
                    if !viewModel.typingUsers.isEmpty {
                        typingIndicator
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
                }
                .padding(.vertical, 20)
            }
            .onTapGesture { isFocused = false }
            .onChange(of: viewModel.messages) { _ in
                scrollToBottom(proxy: proxy)
            }
            .onChange(of: viewModel.messageText) { newValue in
                viewModel.setTyping(!newValue.isEmpty)
            }
        }
    }
    
    // MARK: - Хедер чата
    private var chatHeader: some View {
        let otherUserId = viewModel.chat.participantIds.first(where: { $0 != viewModel.currentUserId }) ?? ""
        
        return HStack(spacing: 12) {
            NavigationLink(destination: ChatUserProfileView(userId: otherUserId)) {
                AvatarView(
                    urlString: viewModel.chat.isGroup ?
                        viewModel.chat.chatPhotoURL :
                        (viewModel.otherUserAvatarURL ?? viewModel.chat.participantAvatarURL ?? viewModel.chat.chatPhotoURL),
                    name: viewModel.chat.isGroup ? (viewModel.chat.chatName ?? "G") : (viewModel.chat.chatName ?? "U"),
                    id: otherUserId,
                    size: 38
                )
            }
            .buttonStyle(PlainButtonStyle())

            VStack(alignment: .leading, spacing: 1) {
                Text(viewModel.chat.chatName ?? "Чат")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)

                HStack(spacing: 4) {
                    if viewModel.isTyping {
                        Text(viewModel.computedStatusText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.blue)
                    } else {
                        if !viewModel.chat.isGroup {
                            Circle()
                                .fill(viewModel.isOtherUserOnline ? Color.green : Color.gray)
                                .frame(width: 4, height: 4)
                        }
                        
                        Text(viewModel.computedStatusText)
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: viewModel.isTyping)
            }
            Spacer()
        }
        .padding(.leading, -8)
    }
    
    // MARK: - Индикатор печатания
    private var typingIndicator: some View {
        HStack(spacing: 8) {
            TypingDotsAnimation()
                .frame(width: 40, height: 20)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
            Spacer()
        }
        .padding(.leading, 16)
    }

    private var messageInputBar: some View {
        VStack(spacing: 0) {
            HStack(alignment: .bottom, spacing: 12) {
                Button {
                    showImagePicker = true
                } label: {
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
