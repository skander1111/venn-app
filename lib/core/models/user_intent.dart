import 'package:flutter/material.dart';

enum UserIntent {
  dating,
  friends,
  activity,
  networking,
  chat,
}

extension UserIntentExtension on UserIntent {
  String get label {
    switch (this) {
      case UserIntent.dating:     return 'Dating';
      case UserIntent.friends:    return 'Friends';
      case UserIntent.activity:   return 'Activity';
      case UserIntent.networking: return 'Networking';
      case UserIntent.chat:       return 'Just chatting';
    }
  }

  String get emoji {
    switch (this) {
      case UserIntent.dating:     return '❤️';
      case UserIntent.friends:    return '👋';
      case UserIntent.activity:   return '🎯';
      case UserIntent.networking: return '🌐';
      case UserIntent.chat:       return '💬';
    }
  }

  String get intentName {
    switch (this) {
      case UserIntent.dating:     return 'dating';
      case UserIntent.friends:    return 'friends';
      case UserIntent.activity:   return 'activity';
      case UserIntent.networking: return 'networking';
      case UserIntent.chat:       return 'chat';
    }
  }

  Color get color {
    switch (this) {
      case UserIntent.dating:     return const Color(0xFFE8426A);
      case UserIntent.friends:    return const Color(0xFF06D6A0);
      case UserIntent.activity:   return const Color(0xFFFF8C42);
      case UserIntent.networking: return const Color(0xFF4CC9F0);
      case UserIntent.chat:       return const Color(0xFF7B5CFF);
    }
  }

  String get description {
    switch (this) {
      case UserIntent.dating:     return 'Looking for a romantic connection';
      case UserIntent.friends:    return 'Open to making new friends';
      case UserIntent.activity:   return 'Find a gym partner, study buddy, etc.';
      case UserIntent.networking: return 'Professional connections';
      case UserIntent.chat:       return 'Just open to a good conversation';
    }
  }

  static UserIntent fromString(String value) {
    switch (value) {
      case 'dating':     return UserIntent.dating;
      case 'friends':    return UserIntent.friends;
      case 'activity':   return UserIntent.activity;
      case 'networking': return UserIntent.networking;
      default:           return UserIntent.chat;
    }
  }
}

const List<UserIntent> kAllIntents = UserIntent.values;
