import 'package:supabase_flutter/supabase_flutter.dart';

class ChatService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user ID
  String? get currentUserId => _supabase.auth.currentUser?.id;

  // Get or create conversation for customer
  Future<Map<String, dynamic>> getOrCreateConversation({String? subject}) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      // Try to get existing open conversation
      final existing = await _supabase
          .from('conversations')
          .select()
          .eq('customer_id', currentUserId!)
          .eq('status', 'open')
          .maybeSingle();

      if (existing != null) {
        return existing;
      }

      // Create new conversation
      final conversation = await _supabase
          .from('conversations')
          .insert({
            'customer_id': currentUserId!,
            'subject': subject,
            'status': 'open',
          })
          .select()
          .single();

      return conversation;
    } catch (e) {
      rethrow;
    }
  }

  // Get all conversations for customer
  Future<List<Map<String, dynamic>>> getConversations() async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final conversations = await _supabase
          .from('conversations')
          .select()
          .eq('customer_id', currentUserId!)
          .order('last_message_at', ascending: false)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(conversations);
    } catch (e) {
      rethrow;
    }
  }

  // Get messages for a conversation
  Future<List<Map<String, dynamic>>> getMessages(String conversationId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final messages = await _supabase
          .from('messages')
          .select()
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);

      return List<Map<String, dynamic>>.from(messages);
    } catch (e) {
      rethrow;
    }
  }

  // Send a message
  Future<Map<String, dynamic>> sendMessage({
    required String conversationId,
    required String messageText,
    List<String>? attachmentUrls,
  }) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      final message = await _supabase
          .from('messages')
          .insert({
            'conversation_id': conversationId,
            'sender_id': currentUserId!,
            'sender_type': 'customer',
            'message_text': messageText,
            'attachments': attachmentUrls,
            'is_read': false,
          })
          .select()
          .single();

      // Update conversation last_message_at
      await _supabase
          .from('conversations')
          .update({
            'last_message_at': DateTime.now().toIso8601String(),
          })
          .eq('id', conversationId);

      return message;
    } catch (e) {
      rethrow;
    }
  }

  // Mark messages as read
  Future<void> markMessagesAsRead(String conversationId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _supabase
          .from('messages')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toIso8601String(),
          })
          .eq('conversation_id', conversationId)
          .neq('sender_id', currentUserId!); // Only mark admin messages as read
    } catch (e) {
      rethrow;
    }
  }

  // Get unread message count
  Future<int> getUnreadCount() async {
    if (currentUserId == null) {
      return 0;
    }

    try {
      final conversations = await getConversations();
      int totalUnread = 0;

      for (var conversation in conversations) {
        final unreadMessages = await _supabase
            .from('messages')
            .select()
            .eq('conversation_id', conversation['id'])
            .eq('is_read', false)
            .neq('sender_id', currentUserId!);

        totalUnread += (unreadMessages as List).length;
      }

      return totalUnread;
    } catch (e) {
      return 0;
    }
  }

  // Close conversation
  Future<void> closeConversation(String conversationId) async {
    if (currentUserId == null) {
      throw Exception('User not authenticated');
    }

    try {
      await _supabase
          .from('conversations')
          .update({'status': 'closed'})
          .eq('id', conversationId)
          .eq('customer_id', currentUserId!);
    } catch (e) {
      rethrow;
    }
  }
}

