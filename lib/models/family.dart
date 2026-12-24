/// Models for the family-relationship tables (relation_types and
/// family_relationships) from database_schema.sql.
library;

class RelationTypeItem {
  const RelationTypeItem({
    required this.code,
    this.labelHi = '',
    this.labelEn = '',
    this.category = 'blood', // blood | in-law | step | other
    this.reciprocalCode,
    this.isCustom = false,
  });

  final String code;
  final String labelHi;
  final String labelEn;
  final String category;
  final String? reciprocalCode;
  final bool isCustom;

  RelationTypeItem copyWith({
    String? code,
    String? labelHi,
    String? labelEn,
    String? category,
    String? reciprocalCode,
    bool? isCustom,
  }) {
    return RelationTypeItem(
      code: code ?? this.code,
      labelHi: labelHi ?? this.labelHi,
      labelEn: labelEn ?? this.labelEn,
      category: category ?? this.category,
      reciprocalCode: reciprocalCode ?? this.reciprocalCode,
      isCustom: isCustom ?? this.isCustom,
    );
  }
}

class FamilyRelationItem {
  const FamilyRelationItem({
    this.relationId = 0,
    required this.userUid,
    this.relatedUserUid,
    this.relatedShardId,
    required this.relationCode,
    this.customLabel,
    this.relativeName,
    this.relativeMobile,
    this.notes,
    this.dataSource,
    this.createdAt,
  });

  final int relationId;
  final int userUid;
  final int? relatedUserUid;
  final int? relatedShardId;
  final String relationCode;
  final String? customLabel;
  final String? relativeName;
  final String? relativeMobile;
  final String? notes;
  final String? dataSource;
  final String? createdAt;

  FamilyRelationItem copyWith({
    int? relationId,
    int? userUid,
    int? relatedUserUid,
    int? relatedShardId,
    String? relationCode,
    String? customLabel,
    String? relativeName,
    String? relativeMobile,
    String? notes,
    String? dataSource,
    String? createdAt,
  }) {
    return FamilyRelationItem(
      relationId: relationId ?? this.relationId,
      userUid: userUid ?? this.userUid,
      relatedUserUid: relatedUserUid ?? this.relatedUserUid,
      relatedShardId: relatedShardId ?? this.relatedShardId,
      relationCode: relationCode ?? this.relationCode,
      customLabel: customLabel ?? this.customLabel,
      relativeName: relativeName ?? this.relativeName,
      relativeMobile: relativeMobile ?? this.relativeMobile,
      notes: notes ?? this.notes,
      dataSource: dataSource ?? this.dataSource,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Mirrors the seed INSERT in database_schema.sql (TABLE 12).
const List<RelationTypeItem> relationTypeSeeds = [
  RelationTypeItem(code: 'other', labelHi: 'अन्य', labelEn: 'Other / Custom', category: 'other'),
  RelationTypeItem(code: 'father', labelHi: 'पिता', labelEn: 'Father', category: 'blood', reciprocalCode: 'son'),
  RelationTypeItem(code: 'mother', labelHi: 'माता', labelEn: 'Mother', category: 'blood', reciprocalCode: 'daughter'),
  RelationTypeItem(code: 'spouse', labelHi: 'पति/पत्नी', labelEn: 'Husband / Wife', category: 'in-law', reciprocalCode: 'spouse'),
  RelationTypeItem(code: 'son', labelHi: 'बेटा', labelEn: 'Son', category: 'blood', reciprocalCode: 'father'),
  RelationTypeItem(code: 'daughter', labelHi: 'बेटी', labelEn: 'Daughter', category: 'blood', reciprocalCode: 'mother'),
  RelationTypeItem(code: 'bhai', labelHi: 'भाई', labelEn: 'Brother', category: 'blood', reciprocalCode: 'behen'),
  RelationTypeItem(code: 'behen', labelHi: 'बहन', labelEn: 'Sister', category: 'blood', reciprocalCode: 'bhai'),
  RelationTypeItem(code: 'chacha', labelHi: 'चाचा', labelEn: "Father's brother (paternal uncle)", category: 'blood', reciprocalCode: 'bhatija'),
  RelationTypeItem(code: 'chachi', labelHi: 'चाची', labelEn: "Father's brother's wife", category: 'in-law', reciprocalCode: 'bhatiji'),
  RelationTypeItem(code: 'mama', labelHi: 'मामा', labelEn: "Mother's brother (maternal uncle)", category: 'blood', reciprocalCode: 'bhanja'),
  RelationTypeItem(code: 'mami', labelHi: 'मामी', labelEn: "Mother's brother's wife", category: 'in-law', reciprocalCode: 'bhanji'),
  RelationTypeItem(code: 'phupha', labelHi: 'फुफा', labelEn: "Father's sister's husband", category: 'in-law', reciprocalCode: 'bhatija'),
  RelationTypeItem(code: 'bua', labelHi: 'बुआ', labelEn: "Father's sister", category: 'blood', reciprocalCode: 'bhatiji'),
  RelationTypeItem(code: 'mausi', labelHi: 'मौसी', labelEn: "Mother's sister", category: 'blood', reciprocalCode: 'bhanji'),
  RelationTypeItem(code: 'mausa', labelHi: 'मौसा', labelEn: "Mother's sister's husband", category: 'in-law', reciprocalCode: 'bhanja'),
  RelationTypeItem(code: 'bhabhi', labelHi: 'भाभी', labelEn: "Brother's wife", category: 'in-law', reciprocalCode: 'devar'),
  RelationTypeItem(code: 'devar', labelHi: 'देवर', labelEn: "Husband's younger brother", category: 'in-law', reciprocalCode: 'bhabhi'),
  RelationTypeItem(code: 'jija', labelHi: 'जीजा', labelEn: "Sister's husband", category: 'in-law', reciprocalCode: 'sali'),
  RelationTypeItem(code: 'sali', labelHi: 'साली', labelEn: "Wife's sister", category: 'in-law', reciprocalCode: 'jija'),
  RelationTypeItem(code: 'sasur', labelHi: 'ससुर', labelEn: 'Father-in-law', category: 'in-law', reciprocalCode: 'bahu'),
  RelationTypeItem(code: 'saas', labelHi: 'सास', labelEn: 'Mother-in-law', category: 'in-law', reciprocalCode: 'bahu'),
  RelationTypeItem(code: 'bahu', labelHi: 'बहू', labelEn: 'Daughter-in-law', category: 'in-law', reciprocalCode: 'sasur'),
  RelationTypeItem(code: 'bhatija', labelHi: 'भतीजा', labelEn: "Brother's son (nephew)", category: 'blood', reciprocalCode: 'chacha'),
  RelationTypeItem(code: 'bhatiji', labelHi: 'भतीजी', labelEn: "Brother's daughter (niece)", category: 'blood', reciprocalCode: 'chachi'),
  RelationTypeItem(code: 'bhanja', labelHi: 'भानजा', labelEn: "Sister's son (nephew)", category: 'blood', reciprocalCode: 'mama'),
  RelationTypeItem(code: 'bhanji', labelHi: 'भानजी', labelEn: "Sister's daughter (niece)", category: 'blood', reciprocalCode: 'mami'),
];
