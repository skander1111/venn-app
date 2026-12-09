import 'package:flutter/material.dart';

import '../theme/venn_colors.dart';
enum UserIntent {
  friends,
  activity,
  networking,
  chat,
}

extension UserIntentExtension on UserIntent {
  String get label {
    switch (this) {
      case UserIntent.friends:    return 'Friends';
      case UserIntent.activity:   return 'Activity';
      case UserIntent.networking: return 'Networking';
      case UserIntent.chat:       return 'Just chatting';
    }
  }

  String get emoji {
    switch (this) {
      case UserIntent.friends:    return '👋';
      case UserIntent.activity:   return '🎯';
      case UserIntent.networking: return '🌐';
      case UserIntent.chat:       return '💬';
    }
  }

  String get intentName {
    switch (this) {
      case UserIntent.friends:    return 'friends';
      case UserIntent.activity:   return 'activity';
      case UserIntent.networking: return 'networking';
      case UserIntent.chat:       return 'chat';
    }
  }

  Color get color {
    switch (this) {
      case UserIntent.friends:    return VennColors.green;
      case UserIntent.activity:   return VennColors.orangeSoft;
      case UserIntent.networking: return VennColors.sky;
      case UserIntent.chat:       return VennColors.sky;
    }
  }

  String get description {
    switch (this) {
      case UserIntent.friends:    return 'Open to making new friends';
      case UserIntent.activity:   return 'Find a gym partner, study buddy, etc.';
      case UserIntent.networking: return 'Professional connections';
      case UserIntent.chat:       return 'Just open to a good conversation';
    }
  }

  static UserIntent fromString(String value) {
    switch (value) {
      case 'dating':     return UserIntent.friends; // dating removed in v2
      case 'friends':    return UserIntent.friends;
      case 'activity':   return UserIntent.activity;
      case 'networking': return UserIntent.networking;
      default:           return UserIntent.chat;
    }
  }
}

const List<UserIntent> kAllIntents = UserIntent.values;
