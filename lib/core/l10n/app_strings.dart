import 'package:flutter/material.dart';

/// Access all translated UI strings via [S.of(context)].
class S {
  final String _lang;
  const S._(this._lang);

  static S of(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return S._(code);
  }

  String _t(Map<String, String> map) => map[_lang] ?? map['en']!;

  // ── Bottom nav ───────────────────────────────────────────────────────────────
  String get navMap => _t({'en': 'Map', 'fr': 'Carte', 'zh': '地图', 'hi': 'मानचित्र', 'ar': 'الخريطة'});
  String get navMood => _t({'en': 'Mood', 'fr': 'Ambiance', 'zh': '心情', 'hi': 'मूड', 'ar': 'المزاج'});
  String get navStories => _t({'en': 'Moments', 'fr': 'Moments', 'zh': '时刻', 'hi': 'पल', 'ar': 'لحظات'});
  String get navChats => _t({'en': 'Chats', 'fr': 'Chats', 'zh': '聊天', 'hi': 'चैट', 'ar': 'المحادثات'});
  String get navProfile => _t({'en': 'Profile', 'fr': 'Profil', 'zh': '我的', 'hi': 'प्रोफ़ाइल', 'ar': 'ملفي'});

  // ── Section headers ──────────────────────────────────────────────────────────
  String get sectionProfile => _t({'en': 'Profile', 'fr': 'Profil', 'zh': '个人资料', 'hi': 'प्रोफ़ाइल', 'ar': 'الملف الشخصي'});
  String get sectionReputation => _t({'en': 'REPUTATION', 'fr': 'RÉPUTATION', 'zh': '声誉', 'hi': 'प्रतिष्ठा', 'ar': 'السمعة'});
  String get sectionPremium => _t({'en': 'PREMIUM', 'fr': 'PREMIUM', 'zh': '高级版', 'hi': 'प्रीमियम', 'ar': 'المميز'});
  String get sectionSettings => _t({'en': 'SETTINGS', 'fr': 'PARAMÈTRES', 'zh': '设置', 'hi': 'सेटिंग्स', 'ar': 'الإعدادات'});
  String get sectionAccount => _t({'en': 'ACCOUNT', 'fr': 'COMPTE', 'zh': '账户', 'hi': 'खाता', 'ar': 'الحساب'});

  // ── Profile settings tiles ───────────────────────────────────────────────────
  String get visibleToOthers => _t({'en': 'Visible to others', 'fr': 'Visible par les autres', 'zh': '对他人可见', 'hi': 'दूसरों को दिखाई दे रहे हैं', 'ar': 'مرئي للآخرين'});
  String get invisible => _t({'en': 'Invisible', 'fr': 'Invisible', 'zh': '隐身', 'hi': 'अदृश्य', 'ar': 'غير مرئي'});
  String get visibleSub => _t({'en': 'People nearby can find you', 'fr': 'Les gens à proximité peuvent vous trouver', 'zh': '附近的人可以找到你', 'hi': 'आस-पास के लोग आपको ढूंढ सकते हैं', 'ar': 'يمكن للأشخاص القريبين إيجادك'});
  String get invisibleSub => _t({'en': 'You are hidden from discovery', 'fr': 'Vous êtes masqué de la découverte', 'zh': '你已从发现中隐藏', 'hi': 'आप खोज से छिपे हैं', 'ar': 'أنت مخفي من الاكتشاف'});
  String get discoveryMode => _t({'en': 'Discovery Mode', 'fr': 'Mode découverte', 'zh': '发现模式', 'hi': 'खोज मोड', 'ar': 'وضع الاكتشاف'});
  String get hideReputation => _t({'en': 'Hide Reputation', 'fr': 'Masquer la réputation', 'zh': '隐藏声誉', 'hi': 'प्रतिष्ठा छुपाएं', 'ar': 'إخفاء السمعة'});
  String get hideReputationSub => _t({'en': "Others won't see your score", 'fr': 'Les autres ne verront pas votre score', 'zh': '其他人看不到你的评分', 'hi': 'दूसरे आपका स्कोर नहीं देखेंगे', 'ar': 'لن يرى الآخرون تقييمك'});

  String get language => _t({'en': 'Language', 'fr': 'Langue', 'zh': '语言', 'hi': 'भाषा', 'ar': 'اللغة'});
  String get languageSub => _t({'en': 'Choose your language', 'fr': 'Choisir votre langue', 'zh': '选择您的语言', 'hi': 'अपनी भाषा चुनें', 'ar': 'اختر لغتك'});

  // ── Account tiles ────────────────────────────────────────────────────────────
  String get privacyPolicy => _t({'en': 'Privacy Policy', 'fr': 'Politique de confidentialité', 'zh': '隐私政策', 'hi': 'गोपनीयता नीति', 'ar': 'سياسة الخصوصية'});
  String get privacyPolicySub => _t({'en': 'How we handle your data', 'fr': 'Comment nous traitons vos données', 'zh': '我们如何处理您的数据', 'hi': 'हम आपका डेटा कैसे संभालते हैं', 'ar': 'كيف نتعامل مع بياناتك'});
  String get terms => _t({'en': 'Terms of Service', 'fr': "Conditions d'utilisation", 'zh': '服务条款', 'hi': 'सेवा की शर्तें', 'ar': 'شروط الخدمة'});
  String get termsSub => _t({'en': 'Rules for using Venn', 'fr': "Règles d'utilisation de Venn", 'zh': 'Venn使用规则', 'hi': 'Venn उपयोग के नियम', 'ar': 'قواعد استخدام Venn'});
  String get signOut => _t({'en': 'Sign Out', 'fr': 'Se déconnecter', 'zh': '退出登录', 'hi': 'साइन आउट', 'ar': 'تسجيل الخروج'});
  String get signOutSub => _t({'en': 'Log out of your account', 'fr': 'Quitter votre compte', 'zh': '退出您的账户', 'hi': 'अपने खाते से बाहर निकलें', 'ar': 'الخروج من حسابك'});
  String get deleteAccount => _t({'en': 'Delete Account', 'fr': 'Supprimer le compte', 'zh': '删除账户', 'hi': 'खाता हटाएं', 'ar': 'حذف الحساب'});
  String get deleteAccountSub => _t({'en': 'Permanently remove all your data', 'fr': 'Supprimer définitivement vos données', 'zh': '永久删除所有数据', 'hi': 'अपना सारा डेटा स्थायी रूप से हटाएं', 'ar': 'إزالة جميع بياناتك نهائياً'});

  // ── Premium ──────────────────────────────────────────────────────────────────
  String get premiumActive => _t({'en': 'Venn Premium Active', 'fr': 'Venn Premium Actif', 'zh': 'Venn高级版已激活', 'hi': 'Venn प्रीमियम सक्रिय', 'ar': 'Venn المميز نشط'});
  String get upgradeToPremium => _t({'en': 'Upgrade to Premium', 'fr': 'Passer à Premium', 'zh': '升级到高级版', 'hi': 'प्रीमियम में अपग्रेड करें', 'ar': 'الترقية إلى المميز'});
  String get allFeaturesUnlocked => _t({'en': 'All features unlocked', 'fr': 'Toutes les fonctionnalités débloquées', 'zh': '所有功能已解锁', 'hi': 'सभी सुविधाएं अनलॉक', 'ar': 'جميع الميزات مفعّلة'});
  String get readReceiptsSub => _t({'en': 'Read receipts, analytics & more', 'fr': 'Confirmations de lecture & plus', 'zh': '已读回执、分析等更多功能', 'hi': 'रसीद पढ़ें, विश्लेषण और बहुत कुछ', 'ar': 'إيصالات القراءة والتحليلات والمزيد'});

  // ── Discovery mode labels ────────────────────────────────────────────────────
  String discoveryModeLabel(String mode) {
    switch (mode) {
      case 'gps':
        return _t({'en': 'GPS Only — 100m', 'fr': 'GPS seulement — 100m', 'zh': '仅GPS — 100m', 'hi': 'केवल GPS — 100m', 'ar': 'GPS فقط — 100م'});
      case 'ble':
        return _t({'en': 'Bluetooth Only — 30m', 'fr': 'Bluetooth seulement — 30m', 'zh': '仅蓝牙 — 30m', 'hi': 'केवल Bluetooth — 30m', 'ar': 'بلوتوث فقط — 30م'});
      default:
        return _t({'en': 'GPS + Bluetooth — Best', 'fr': 'GPS + Bluetooth — Optimal', 'zh': 'GPS + 蓝牙 — 最佳', 'hi': 'GPS + Bluetooth — सर्वश्रेष्ठ', 'ar': 'GPS + بلوتوث — الأفضل'});
    }
  }

  // ── Language page ────────────────────────────────────────────────────────────
  String get chooseLanguage => _t({'en': 'Language', 'fr': 'Langue', 'zh': '语言', 'hi': 'भाषा', 'ar': 'اللغة'});
  String get chooseLanguageSub => _t({'en': 'Select your preferred language', 'fr': 'Sélectionnez votre langue préférée', 'zh': '选择您的首选语言', 'hi': 'अपनी पसंदीदा भाषा चुनें', 'ar': 'اختر لغتك المفضلة'});
}
