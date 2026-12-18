import 'dart:ui' show Locale;
import 'app_localizations.dart';
import 'app_localizations_en.dart';

AppLocalizations registrationMessages(String locale) => locale == 'ar'
    ? RegistrationArabic()
    : lookupAppLocalizations(Locale(locale));

/// Only used by the registration routes and their API errors.
class RegistrationArabic extends AppLocalizationsEn {
  RegistrationArabic() : super('ar');
  @override
  String get placesAutocompleteUnavailable =>
      'تعذّر البحث عن المدن. حاول مجددًا.';
  @override
  String get placesAutocompleteInvalidSelection => 'اختر مدينة من القائمة.';
  @override
  String get registrationVerifiedContact => 'تم التأكيد';
  @override
  String get registrationUnverifiedContact => 'غير مؤكّد';
  @override
  String get registrationGetEmailCode => 'إرسال الرمز بالبريد الإلكتروني';
  @override
  String get registrationPasswordWithLength => 'كلمة المرور (٨–١٠٠ حرف)';
  @override
  String otpSentTo(String contact) => 'أرسلنا الرمز إلى $contact';
  @override
  String resendCooldown(int seconds) => 'إعادة الإرسال بعد $seconds ث';
  @override
  String get registerHubEyebrow => 'إنشاء حساب';
  @override
  String get registerHubParent => 'ولي أمر';
  @override
  String get registrationPhoneLabel => 'رقم الهاتف مع رمز البلد';
  @override
  String get registerHubTeacher => 'معلّم أو مدرّس خصوصي';
  @override
  String get registerHubNetworkOwner => 'أمثّل مدرسة أو شبكة مراكز';
  @override
  String get registerHasAccount => 'لديك حساب؟';
  @override
  String get registerLoginLink => 'تسجيل الدخول';
  @override
  String get registerWizardStepContact => 'التواصل';
  @override
  String get registerWizardStepOtp => 'الرمز';
  @override
  String get registerWizardStepProfile => 'الملف الشخصي';
  @override
  String get registerContactStepTitle => 'بيانات التواصل';
  @override
  String get registerOtpStepTitle => 'رمز التأكيد';
  @override
  String get registerProfileParentTitle => 'تسجيل ولي أمر';
  @override
  String get registerProfileTeacherTitle => 'تسجيل معلّم';
  @override
  String get registerProfileNetworkTitle => 'تسجيل مالك مدرسة';
  @override
  String get registerWizardOtpSubmit => 'تأكيد';
  @override
  String get registerWizardOtpBack => 'تعديل بيانات التواصل';
  @override
  String get registerParentRelationshipLabel => 'صلة القرابة';
  @override
  String get registrationEmailChoice => 'استخدام البريد الإلكتروني';
  @override
  String get registrationAutoChoice => 'استخدام رسالة نصية إن أمكن';
  @override
  String get registrationNoLastName => 'ليس لديّ اسم عائلة';
  @override
  String get registrationExtraName => 'أسماء إضافية (اختياري)';
  @override
  String get registrationCity => 'اختر المدينة';
  @override
  String get registrationRequiredFields => 'أكمل الحقول المطلوبة.';
  @override
  String get phoneLabel => 'رقم الهاتف مع رمز البلد';
  @override
  String get emailLabel => 'البريد الإلكتروني';
  @override
  String get firstNameLabel => 'الاسم الأول';
  @override
  String get lastNameLabel => 'اسم العائلة';
  @override
  String get networkNameLabel => 'اسم المدرسة أو الشبكة';
  @override
  String get dateOfBirthLabel => 'تاريخ الميلاد';
  @override
  String get getCodeButton => 'إرسال الرمز';
  @override
  String get codeResent => 'أرسلنا رمزًا جديدًا.';
  @override
  String get resendCode => 'إعادة إرسال الرمز';
  @override
  String get enterSixDigitCode => 'أدخل الرمز المكوّن من ستة أرقام.';
  @override
  String get enterContact => 'أدخل الهاتف والبريد الإلكتروني.';
  @override
  String get verifyContactFirst => 'أكّد وسيلة التواصل أولًا.';
  @override
  String get createAccountButton => 'إنشاء حساب';
  @override
  String get requestFailed => 'تعذّر إكمال الطلب. حاول مجددًا.';
  @override
  String get createAccountFailed => 'تعذّر إنشاء الحساب.';
  @override
  String get verifyCodeFailed => 'تعذّر تأكيد الرمز.';
  @override
  String get sendCodeFailed => 'تعذّر إرسال الرمز.';
  @override
  String get resendFailed => 'تعذّر إعادة إرسال الرمز.';
  @override
  String get verifyContactFailed => 'تعذّر التأكيد.';
  @override
  String get invalidDateOfBirth => 'تحقّق من تاريخ الميلاد.';
  @override
  String get languageLabel => 'اللغة';
  @override
  String get authLegalLink => 'المعلومات القانونية';
  @override
  String get parentBack => 'رجوع';
  @override
  String get parentGuardiansRelationshipFather => 'الأب';
  @override
  String get parentGuardiansRelationshipMother => 'الأم';
  @override
  String get parentGuardiansRelationshipGrandfather => 'الجدّ';
  @override
  String get parentGuardiansRelationshipGrandmother => 'الجدّة';
  @override
  String get passwordLabel => 'كلمة المرور';
  @override
  String get repeatPasswordLabel => 'تأكيد كلمة المرور';
  @override
  String get passwordShow => 'إظهار كلمة المرور';
  @override
  String get passwordHide => 'إخفاء كلمة المرور';
  @override
  String get passwordCapsLock => 'مفتاح الأحرف الكبيرة مفعّل';
  @override
  String get passwordsDoNotMatch => 'كلمتا المرور غير متطابقتين.';
  @override
  String get registrationChildDocument =>
      'الموافقة على معالجة بيانات الطفل (بالإنجليزية)';
  @override
  String get registrationPrivacyLink => 'سياسة الخصوصية (بالإنجليزية)';
  @override
  String get registrationTermsLink => 'اتفاقية الاستخدام (بالإنجليزية)';
  @override
  String get registrationTermsRequired => 'اقرأ الاتفاقية ووافق عليها أولًا.';
  @override
  String get registerSchoolOffersTitle => 'دعوات المدارس';
  @override
  String get registerSchoolOffersLead =>
      'اختر الأطفال الذين تريد ربطهم بحسابك.';
  @override
  String get registerSchoolOffersSelectOne => 'اختر طفلًا واحدًا على الأقل.';
  @override
  String get registerSchoolOffersContinue => 'المتابعة مع المحدّد';
  @override
  String get registerSchoolOffersSkip => 'متابعة دون مدرسة';
  @override
  String get parentConfirmFamilyChildrenAuthorityDeclared =>
      'أؤكد أنني الممثل القانوني لهذا الطفل بالصفة المحددة، وأن صلاحياتي لم تنتهِ ولم تُقيّد، ولم يثبت وجود تضارب في المصالح. سأبلغ LARNES بأي تغيير في صلاحياتي.';
  @override
  String get parentConfirmFamilyChildrenConsentAccepted =>
      'أوافق على معالجة البيانات الشخصية لهذا الطفل.';
  @override
  String get parentConfirmFamilyChildrenConsentRequired =>
      'أكّد صفتك واقرأ الموافقة على معالجة البيانات.';
  @override
  String get registrationTermsParent => 'أوافق على اتفاقية الاستخدام.';
  @override
  String get registrationTermsTeacher => 'أوافق على اتفاقية الاستخدام.';
  @override
  String get registrationTermsNetworkOwner => 'أوافق على اتفاقية الاستخدام.';
}
