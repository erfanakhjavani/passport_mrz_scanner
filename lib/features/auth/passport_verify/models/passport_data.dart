class PassportData {
  final String documentCode;
  final String issuingCountry;
  final String surname;
  final String givenNames;
  final String passportNumber;
  final String nationality;
  final String birthDate;
  final String sex;
  final String expiryDate;
  final String personalNumber;
  final String rawMrz;

  const PassportData({
    required this.documentCode,
    required this.issuingCountry,
    required this.surname,
    required this.givenNames,
    required this.passportNumber,
    required this.nationality,
    required this.birthDate,
    required this.sex,
    required this.expiryDate,
    required this.personalNumber,
    required this.rawMrz,
  });

  PassportData copyWith({
    String? documentCode,
    String? issuingCountry,
    String? surname,
    String? givenNames,
    String? passportNumber,
    String? nationality,
    String? birthDate,
    String? sex,
    String? expiryDate,
    String? personalNumber,
    String? rawMrz,
  }) {
    return PassportData(
      documentCode: documentCode ?? this.documentCode,
      issuingCountry: issuingCountry ?? this.issuingCountry,
      surname: surname ?? this.surname,
      givenNames: givenNames ?? this.givenNames,
      passportNumber: passportNumber ?? this.passportNumber,
      nationality: nationality ?? this.nationality,
      birthDate: birthDate ?? this.birthDate,
      sex: sex ?? this.sex,
      expiryDate: expiryDate ?? this.expiryDate,
      personalNumber: personalNumber ?? this.personalNumber,
      rawMrz: rawMrz ?? this.rawMrz,
    );
  }

  Map<String, dynamic> toMap() => {
    'documentCode': documentCode,
    'issuingCountry': issuingCountry,
    'surname': surname,
    'givenNames': givenNames,
    'passportNumber': passportNumber,
    'nationality': nationality,
    'birthDate': birthDate,
    'sex': sex,
    'expiryDate': expiryDate,
    'personalNumber': personalNumber,
    'rawMrz': rawMrz,
  };

  factory PassportData.fromMap(Map<String, dynamic> map) => PassportData(
    documentCode: map['documentCode'] as String? ?? '',
    issuingCountry: map['issuingCountry'] as String? ?? '',
    surname: map['surname'] as String? ?? '',
    givenNames: map['givenNames'] as String? ?? '',
    passportNumber: map['passportNumber'] as String? ?? '',
    nationality: map['nationality'] as String? ?? '',
    birthDate: map['birthDate'] as String? ?? '',
    sex: map['sex'] as String? ?? '',
    expiryDate: map['expiryDate'] as String? ?? '',
    personalNumber: map['personalNumber'] as String? ?? '',
    rawMrz: map['rawMrz'] as String? ?? '',
  );
}
