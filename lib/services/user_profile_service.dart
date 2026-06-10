import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UserProfileService {
  static final UserProfileService _instance = UserProfileService._internal();

  factory UserProfileService() => _instance;

  UserProfileService._internal();

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      FirebaseFirestore.instance.collection('users');

  Future<Map<String, dynamic>?> resolveUserProfileData(User user) async {
    final uidDoc = await _usersCollection.doc(user.uid).get();
    final uidData = uidDoc.data();

    final legacyDoc = await _findLegacyUserDocument(
      user,
      excludedDocumentId: user.uid,
    );
    final legacyData = legacyDoc?.data();

    final mergedSource = _mergeMapsPreferFilled(
      primary: uidData,
      secondary: legacyData,
    );

    if (mergedSource == null || mergedSource.isEmpty) {
      return null;
    }

    final canonicalData = buildProfileData(
      mergedSource,
      authUser: user,
      fallbackEmail: user.email,
      sourceDocumentId: legacyDoc?.id,
    );

    final resolvedData = <String, dynamic>{
      ...mergedSource,
      ...canonicalData,
      'uid': user.uid,
      if (canonicalData['email'] != null) 'email': canonicalData['email'],
    };

    final shouldSyncToUid =
        legacyDoc != null || uidData == null || !_containsAllResolvedFields(uidData, resolvedData);

    if (shouldSyncToUid) {
      await _usersCollection.doc(user.uid).set(resolvedData, SetOptions(merge: true));
    }

    return resolvedData;
  }

  Future<ResolvedUserIdentity> resolveUserIdentity(User user) async {
    final profileData = await resolveUserProfileData(user);
    final canonicalProfile = buildProfileData(
      profileData,
      authUser: user,
      fallbackEmail: user.email,
    );

    final uid = user.uid;
    final employeeId = readString(canonicalProfile['employeeId']);
    final email = readString(canonicalProfile['email']) ?? readString(user.email);
    final emailPrefix =
        email == null ? null : email.split('@').first.trim();
    final name = readString(canonicalProfile['name']) ?? readString(user.displayName);
    final userKey = uid;

    final identityKeys = <String>{
      userKey,
      if (employeeId != null) employeeId,
      if (email != null) email,
      if (emailPrefix != null && emailPrefix.isNotEmpty) emailPrefix,
    }.toList();

    return ResolvedUserIdentity(
      userKey: userKey,
      uid: uid,
      employeeId: employeeId,
      email: email,
      name: name,
      identityKeys: identityKeys,
      profileData: canonicalProfile,
    );
  }

  Map<String, dynamic> buildProfileData(
    Map<String, dynamic>? firestoreData, {
    User? authUser,
    String? fallbackEmail,
    String? sourceDocumentId,
  }) {
    final source = _expandProfileSource(firestoreData);
    final firstName = readAnyString(source, const ['firstName', 'first_name']);
    final lastName = readAnyString(source, const ['lastName', 'last_name']);

    final resolvedName =
        readAnyString(source, const [
          'name',
          'fullName',
          'full_name',
          'displayName',
          'display_name',
          'username',
          'userName',
        ]) ??
        _joinName(firstName, lastName) ??
        authUser?.displayName;

    final resolvedEmail =
        readAnyString(source, const ['email', 'userEmail', 'emailAddress']) ??
        fallbackEmail;

    return {
      'name': resolvedName,
      'email': resolvedEmail,
      'role': readAnyString(source, const [
        'role',
        'userRole',
        'user_role',
        'accountRole',
        'account_role',
        'accessLevel',
        'access_level',
        'userType',
        'user_type',
        'position',
        'jobTitle',
        'job_title',
        'title',
        'designation',
      ]),
      'company': readAnyString(source, const [
        'company',
        'companyName',
        'company_name',
        'organization',
        'organisation',
        'employer',
      ]),
      'phone': readAnyString(source, const [
        'phone',
        'phoneNumber',
        'phone_number',
        'mobile',
        'mobileNumber',
        'mobile_number',
        'contactNumber',
        'contact_number',
      ]),
      'status': readAnyString(source, const [
        'status',
        'accountStatus',
        'account_status',
        'userStatus',
        'user_status',
      ]),
      'employeeId':
          readAnyString(source, const [
            'employeeId',
            'employeeID',
            'employee_id',
            'employeeNo',
            'employee_no',
            'employeeNumber',
            'employee_number',
            'staffId',
            'staffID',
            'staff_id',
            'staffNo',
            'staff_no',
            'staffNumber',
            'staff_number',
            'id',
            'idNo',
            'id_no',
            'badgeId',
            'badge_id',
          ]) ??
          _readDocumentIdFallback(sourceDocumentId),
      'gender': readAnyString(source, const [
        'gender',
        'sex',
        'jantina',
        'genderType',
        'gender_type',
      ]),
      'department': readAnyString(source, const [
        'department',
        'departmentName',
        'department_name',
        'dept',
        'division',
        'unit',
        'team',
        'section',
      ]),
      'location': readAnyString(source, const [
        'location',
        'address',
        'branch',
        'site',
        'office',
      ]),
      'joined': readJoinedValue(
        readAnyValue(source, const [
          'joined',
          'joinDate',
          'join_date',
          'joiningDate',
          'joining_date',
          'createdAt',
          'created_at',
          'registeredAt',
          'registered_at',
          'dateJoined',
          'date_joined',
        ]),
      ),
      'selectedAvatar': readAnyString(source, const [
        'selectedAvatar',
        'avatar',
        'avatarKey',
        'avatar_key',
        'profileAvatar',
        'profile_avatar',
      ]),
    };
  }

  String? readString(dynamic value) {
    if (value == null) return null;
    if (value is String) {
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
    return value.toString();
  }

  dynamic readAnyValue(Map<String, dynamic> source, List<String> keys) {
    final expandedSource = _expandProfileSource(source);
    final normalizedLookup = _buildNormalizedLookup(expandedSource);

    for (final key in keys) {
      final normalizedKey = _normalizeKey(key);
      if (!normalizedLookup.containsKey(normalizedKey)) continue;

      final value = normalizedLookup[normalizedKey];
      if (value == null) continue;
      if (value is String && value.trim().isEmpty) continue;
      return value;
    }

    return null;
  }

  String? readAnyString(Map<String, dynamic> source, List<String> keys) {
    return readString(readAnyValue(source, keys));
  }

  String? readJoinedValue(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) {
      final date = value.toDate();
      return '${date.day}/${date.month}/${date.year}';
    }
    if (value is DateTime) {
      return '${value.day}/${value.month}/${value.year}';
    }
    return readString(value);
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _findLegacyUserDocument(
    User user, {
    String? excludedDocumentId,
  }) async {
    final email = readString(user.email);
    final emailLower = email?.toLowerCase();
    final emailPrefix =
        email == null ? null : email.split('@').first.trim();
    final emailPrefixLower = emailPrefix?.toLowerCase();

    final documentCandidates = <String>{
      if (email != null) email,
      if (emailLower != null) emailLower,
      if (emailPrefix != null) emailPrefix,
      if (emailPrefixLower != null) emailPrefixLower,
    };

    for (final documentId in documentCandidates) {
      if (documentId.isEmpty || documentId == excludedDocumentId) continue;
      final doc = await _usersCollection.doc(documentId).get();
      if (doc.exists) return doc;
    }

    final queryCandidates = <({String field, String value})>{
      if (email != null) (field: 'email', value: email),
      if (emailLower != null) (field: 'email', value: emailLower),
      if (email != null) (field: 'userEmail', value: email),
      if (emailLower != null) (field: 'userEmail', value: emailLower),
      if (email != null) (field: 'emailAddress', value: email),
      if (emailPrefix != null) (field: 'username', value: emailPrefix),
      if (emailPrefixLower != null) (field: 'username', value: emailPrefixLower),
      if (emailPrefix != null) (field: 'userName', value: emailPrefix),
      if (emailPrefixLower != null) (field: 'userName', value: emailPrefixLower),
      if (emailPrefix != null) (field: 'employeeId', value: emailPrefix),
      if (emailPrefix != null) (field: 'staffId', value: emailPrefix),
    };

    for (final candidate in queryCandidates) {
      final doc = await _findFirstUserByField(
        field: candidate.field,
        value: candidate.value,
        excludedDocumentId: excludedDocumentId,
      );
      if (doc != null) return doc;
    }

    return null;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _findFirstUserByField({
    required String field,
    required String value,
    String? excludedDocumentId,
  }) async {
    final snapshot =
        await _usersCollection.where(field, isEqualTo: value).limit(3).get();

    for (final doc in snapshot.docs) {
      if (doc.id == excludedDocumentId) continue;
      return doc;
    }

    return null;
  }

  Map<String, dynamic> _expandProfileSource(Map<String, dynamic>? source) {
    final expanded = <String, dynamic>{};
    if (source == null) return expanded;

    expanded.addAll(source);

    for (final nestedKey in const [
      'profile',
      'employee',
      'user',
      'personalInfo',
      'personalInformation',
      'details',
    ]) {
      final nestedValue = source[nestedKey];
      if (nestedValue is Map) {
        expanded.addAll(Map<String, dynamic>.from(nestedValue));
      }
    }

    return expanded;
  }

  Map<String, dynamic>? _mergeMapsPreferFilled({
    Map<String, dynamic>? primary,
    Map<String, dynamic>? secondary,
  }) {
    if ((primary == null || primary.isEmpty) &&
        (secondary == null || secondary.isEmpty)) {
      return null;
    }

    final merged = <String, dynamic>{};
    if (secondary != null) {
      merged.addAll(secondary);
    }

    if (primary != null) {
      for (final entry in primary.entries) {
        final value = entry.value;
        if (value == null) continue;
        if (value is String && value.trim().isEmpty) continue;
        merged[entry.key] = value;
      }
    }

    return merged;
  }

  bool _containsAllResolvedFields(
    Map<String, dynamic> existing,
    Map<String, dynamic> resolved,
  ) {
    for (final entry in resolved.entries) {
      final existingValue = readString(existing[entry.key]);
      final resolvedValue = readString(entry.value);
      if (resolvedValue == null) continue;
      if (existingValue != resolvedValue) {
        return false;
      }
    }
    return true;
  }

  Map<String, dynamic> _buildNormalizedLookup(Map<String, dynamic> source) {
    final lookup = <String, dynamic>{};
    for (final entry in source.entries) {
      lookup[_normalizeKey(entry.key)] = entry.value;
    }
    return lookup;
  }

  String _normalizeKey(String key) {
    return key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  String? _joinName(String? firstName, String? lastName) {
    final values = [firstName, lastName]
        .whereType<String>()
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    if (values.isEmpty) return null;
    return values.join(' ');
  }

  String? _readDocumentIdFallback(String? documentId) {
    final value = readString(documentId);
    if (value == null) return null;
    if (value.contains('@')) return null;
    if (value.length > 32) return null;
    return value;
  }
}

class ResolvedUserIdentity {
  const ResolvedUserIdentity({
    required this.userKey,
    required this.uid,
    required this.identityKeys,
    required this.profileData,
    this.employeeId,
    this.email,
    this.name,
  });

  final String userKey;
  final String uid;
  final String? employeeId;
  final String? email;
  final String? name;
  final List<String> identityKeys;
  final Map<String, dynamic> profileData;

  List<String> get legacyKeys =>
      identityKeys.where((value) => value != userKey).toList();
}
