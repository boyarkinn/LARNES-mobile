import 'package:larnes_mobile/core/api/register_school_offers_api.dart';

enum RegisterAccountType {
  parent('parent'),
  teacher('teacher'),
  networkOwner('network-owner');

  const RegisterAccountType(this.routeSlug);

  final String routeSlug;

  static RegisterAccountType? fromSlug(String? slug) {
    if (slug == null) {
      return null;
    }
    for (final type in RegisterAccountType.values) {
      if (type.routeSlug == slug) {
        return type;
      }
    }
    return null;
  }

  /// Hub `/register`: network owner hidden while school panel is WIP; deep link still works.
  static const hubVisibleTypes = <RegisterAccountType>[
    RegisterAccountType.parent,
    RegisterAccountType.teacher,
  ];
}

enum RegisterContactChannel { sms, email }

class RegisterFlowData {
  const RegisterFlowData({
    required this.accountType,
    this.redirectPath,
    this.contact = '',
    this.phone = '',
    this.email = '',
    this.channel = RegisterContactChannel.sms,
    this.verificationToken = '',
    this.selectedSchoolOfferChildIds = const [],
    this.primarySchoolOfferChildId,
    this.schoolOffers = const [],
  });

  final RegisterAccountType accountType;
  final String? redirectPath;
  String? get guardianToken {
    if (accountType != RegisterAccountType.parent || redirectPath == null) return null;
    final uri = Uri.tryParse(redirectPath!);
    if (uri == null || uri.hasAuthority || uri.hasScheme || uri.path != '/invite/family-guardian') return null;
    final token = uri.queryParameters['token']?.trim();
    return token == null || token.isEmpty ? null : token;
  }

  final String contact;
  final String phone;
  final String email;

  Map<String, dynamic> get registrationContact => {
    'registrationVersion': 2,
    if (guardianToken != null) 'familyGuardianInviteToken': guardianToken,
    'accountType': accountType == RegisterAccountType.networkOwner
        ? 'network_owner'
        : accountType.name,
    'phone': phone,
    'email': email,
    'channel': channel.name,
    if (contact.isNotEmpty) 'contact': contact,
  };
  final RegisterContactChannel channel;
  final String verificationToken;
  final List<String> selectedSchoolOfferChildIds;
  final String? primarySchoolOfferChildId;
  final List<PendingSchoolOffer> schoolOffers;

  bool get hasSchoolOffers => selectedSchoolOfferChildIds.isNotEmpty;

  RegisterFlowData copyWith({
    String? contact,
    RegisterContactChannel? channel,
    String? verificationToken,
    List<String>? selectedSchoolOfferChildIds,
    String? primarySchoolOfferChildId,
    List<PendingSchoolOffer>? schoolOffers,
  }) {
    return RegisterFlowData(
      accountType: accountType,
      redirectPath: redirectPath,
      phone: phone,
      email: email,
      contact: contact ?? this.contact,
      channel: channel ?? this.channel,
      verificationToken: verificationToken ?? this.verificationToken,
      selectedSchoolOfferChildIds:
          selectedSchoolOfferChildIds ?? this.selectedSchoolOfferChildIds,
      primarySchoolOfferChildId:
          primarySchoolOfferChildId ?? this.primarySchoolOfferChildId,
      schoolOffers: schoolOffers ?? this.schoolOffers,
    );
  }
}
