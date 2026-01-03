import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:safar_cash/core/components/app_snackbar.dart';
import 'package:safar_cash/core/components/buttons.dart';
import 'package:safar_cash/core/components/segmented_toggle.dart';
import 'package:safar_cash/features/auth/phone_auth/domain/phone_country.dart';
import 'package:safar_cash/core/extensions/context_extension.dart';

const int _kMinimumPassportValidityMonths = 6;

DateTime _normalizeToUtcDay(DateTime source) {
  final utc = source.isUtc ? source : source.toUtc();
  return DateTime.utc(utc.year, utc.month, utc.day);
}

bool _hasMinimumPassportValidity(DateTime? expiry) {
  if (expiry == null) return false;
  final normalizedExpiry = _normalizeToUtcDay(expiry);
  final nowUtc = _normalizeToUtcDay(DateTime.now().toUtc());
  final minValid = DateTime.utc(
    nowUtc.year,
    nowUtc.month + _kMinimumPassportValidityMonths,
    nowUtc.day,
  );
  return !normalizedExpiry.isBefore(minValid);
}

enum MrzFormat { td1, td3 }

class MrzValidity {
  const MrzValidity({
    required this.documentNumber,
    required this.birthDate,
    required this.expiryDate,
    required this.composite,
  });

  final bool documentNumber;
  final bool birthDate;
  final bool expiryDate;
  final bool composite;

  bool get allValid => documentNumber && birthDate && expiryDate;
}

class MrzResult {
  const MrzResult({
    required this.format,
    required this.raw,
    required this.documentCode,
    required this.documentNumber,
    required this.documentNumberCheckDigit,
    required this.documentNumberValid,
    required this.issuingCountry,
    required this.nationality,
    required this.surnames,
    required this.givenNames,
    required this.birthDate,
    required this.birthDateValid,
    required this.expiryDate,
    required this.expiryDateValid,
    required this.sex,
    required this.optionalData,
    required this.compositeValid,
  });

  final MrzFormat format;
  final String raw;
  final String documentCode;
  final String documentNumber;
  final String documentNumberCheckDigit;
  final bool documentNumberValid;
  final String issuingCountry;
  final String nationality;
  final String surnames;
  final List<String> givenNames;
  final DateTime? birthDate;
  final bool birthDateValid;
  final DateTime? expiryDate;
  final bool expiryDateValid;
  final String sex;
  final String optionalData;
  final bool compositeValid;

  MrzValidity get validity => MrzValidity(
    documentNumber: documentNumberValid,
    birthDate: birthDateValid,
    expiryDate: expiryDateValid,
    composite: compositeValid,
  );

  bool get hasMinimumExpiry => _hasMinimumPassportValidity(expiryDate);

  bool get isLikelyValid => validity.allValid && hasMinimumExpiry;

  MrzResult copyWith({
    String? documentCode,
    String? documentNumber,
    String? issuingCountry,
    String? nationality,
    String? surnames,
    List<String>? givenNames,
    DateTime? birthDate,
    DateTime? expiryDate,
    String? sex,
    String? optionalData,
  }) {
    return MrzResult(
      format: format,
      raw: raw,
      documentCode: documentCode ?? this.documentCode,
      documentNumber: documentNumber ?? this.documentNumber,
      documentNumberCheckDigit: documentNumberCheckDigit,
      documentNumberValid: documentNumberValid,
      issuingCountry: issuingCountry ?? this.issuingCountry,
      nationality: nationality ?? this.nationality,
      surnames: surnames ?? this.surnames,
      givenNames: givenNames ?? this.givenNames,
      birthDate: birthDate ?? this.birthDate,
      birthDateValid: birthDateValid,
      expiryDate: expiryDate ?? this.expiryDate,
      expiryDateValid: expiryDateValid,
      sex: sex ?? this.sex,
      optionalData: optionalData ?? this.optionalData,
      compositeValid: compositeValid,
    );
  }
}

class MrzParser {
  static MrzResult? tryParse(String input) {
    final normalized = _normalize(input);
    final lines = normalized.split('\n');

    if (lines.length == 2) {
      return _parseTd3(lines);
    }
    if (lines.length == 3) {
      return _parseTd1(lines);
    }
    return null;
  }

  static String _normalize(String input) {
    final cleaned = input
        .toUpperCase()
        .replaceAll('\r', '\n')
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map((line) => line.replaceAll(RegExp(r'[^A-Z0-9<]'), ''))
        .toList();
    return cleaned.join('\n');
  }

  static MrzResult? _parseTd3(List<String> lines) {
    if (lines.length != 2) return null;
    final line1 = _padRight(lines[0], 44);
    final line2 = _padRight(lines[1], 44);
    if (line1.length < 44 || line2.length < 44) return null;

    final documentCode = line1.substring(0, 2).replaceAll('<', '');
    final issuingCountry = line1.substring(2, 5).replaceAll('<', '');
    final namePart = line1.substring(5);
    final nameSections = namePart.split('<<');
    final surnames = nameSections.first.replaceAll('<', ' ').trim();
    final givenNames = nameSections
        .skip(1)
        .join(' ')
        .split('<')
        .where((n) => n.trim().isNotEmpty)
        .map((n) => n.replaceAll('<', ' ').trim())
        .toList();

    final passportNumber = line2.substring(0, 9);
    final passportNumberCheckDigit = line2.substring(9, 10);
    final passportNumberValid = _verifyCheckDigit(
      passportNumber,
      passportNumberCheckDigit,
    );

    final nationality = line2.substring(10, 13).replaceAll('<', '');

    final birthDateRaw = line2.substring(13, 19);
    final birthDateCheck = line2.substring(19, 20);
    final birthDateValid = _verifyCheckDigit(birthDateRaw, birthDateCheck);
    final birthDate = _parseDate(birthDateRaw, preferPast: true);

    final sex = line2.substring(20, 21).replaceAll('<', '');

    final expiryRaw = line2.substring(21, 27);
    final expiryCheck = line2.substring(27, 28);
    final expiryValid = _verifyCheckDigit(expiryRaw, expiryCheck);
    final expiryDate = _parseDate(expiryRaw);

    final optionalData = line2.substring(28, 42);

    final compositeData =
        passportNumber +
        passportNumberCheckDigit +
        birthDateRaw +
        birthDateCheck +
        expiryRaw +
        expiryCheck +
        optionalData;
    final compositeCheck = line2.substring(43, 44);
    final compositeValid = _verifyCheckDigit(compositeData, compositeCheck);

    return MrzResult(
      format: MrzFormat.td3,
      raw: lines.join('\n'),
      documentCode: documentCode,
      documentNumber: passportNumber.replaceAll('<', ''),
      documentNumberCheckDigit: passportNumberCheckDigit,
      documentNumberValid: passportNumberValid,
      issuingCountry: issuingCountry,
      nationality: nationality,
      surnames: surnames,
      givenNames: givenNames,
      birthDate: birthDate,
      birthDateValid: birthDateValid,
      expiryDate: expiryDate,
      expiryDateValid: expiryValid,
      sex: sex.isEmpty ? 'X' : sex,
      optionalData: optionalData.replaceAll('<', '').trim(),
      compositeValid: compositeValid,
    );
  }

  static MrzResult? _parseTd1(List<String> lines) {
    if (lines.length != 3) return null;
    final line1 = _padRight(lines[0], 30);
    final line2 = _padRight(lines[1], 30);
    final line3 = _padRight(lines[2], 30);
    if (line1.length < 30 || line2.length < 30 || line3.length < 30) {
      return null;
    }

    final documentCode = line1.substring(0, 2).replaceAll('<', '');
    final issuingCountry = line1.substring(2, 5).replaceAll('<', '');
    final passportNumber = line1.substring(5, 14);
    final passportNumberCheckDigit = line1.substring(14, 15);
    final passportNumberValid = _verifyCheckDigit(
      passportNumber,
      passportNumberCheckDigit,
    );
    final optionalData1 = line1.substring(15, 30);

    final birthDateRaw = line2.substring(0, 6);
    final birthDateCheck = line2.substring(6, 7);
    final birthDateValid = _verifyCheckDigit(birthDateRaw, birthDateCheck);
    final birthDate = _parseDate(birthDateRaw, preferPast: true);

    final sex = line2.substring(7, 8).replaceAll('<', '');

    final expiryRaw = line2.substring(8, 14);
    final expiryCheck = line2.substring(14, 15);
    final expiryValid = _verifyCheckDigit(expiryRaw, expiryCheck);
    final expiryDate = _parseDate(expiryRaw);

    final nationality = line2.substring(15, 18).replaceAll('<', '');
    final optionalData2 = line2.substring(18, 29);
    final compositeCheck = line2.substring(29, 30);

    final namesPart = line3;
    final nameSections = namesPart.split('<<');
    final surnames = nameSections.first.replaceAll('<', ' ').trim();
    final givenNames = nameSections
        .skip(1)
        .join(' ')
        .split('<')
        .where((n) => n.trim().isNotEmpty)
        .map((n) => n.replaceAll('<', ' ').trim())
        .toList();

    final compositeSource =
        passportNumber +
        passportNumberCheckDigit +
        optionalData1 +
        birthDateRaw +
        birthDateCheck +
        expiryRaw +
        expiryCheck +
        optionalData2;
    final compositeValid = _verifyCheckDigit(compositeSource, compositeCheck);

    return MrzResult(
      format: MrzFormat.td1,
      raw: lines.join('\n'),
      documentCode: documentCode,
      documentNumber: passportNumber.replaceAll('<', ''),
      documentNumberCheckDigit: passportNumberCheckDigit,
      documentNumberValid: passportNumberValid,
      issuingCountry: issuingCountry,
      nationality: nationality,
      surnames: surnames,
      givenNames: givenNames,
      birthDate: birthDate,
      birthDateValid: birthDateValid,
      expiryDate: expiryDate,
      expiryDateValid: expiryValid,
      sex: sex.isEmpty ? 'X' : sex,
      optionalData: (optionalData1 + optionalData2).replaceAll('<', '').trim(),
      compositeValid: compositeValid,
    );
  }

  static bool _verifyCheckDigit(String data, String checkDigit) {
    final expected = _computeCheckDigit(data);
    return expected == checkDigit;
  }

  static String _computeCheckDigit(String data) {
    const weights = [7, 3, 1];
    int sum = 0;
    for (var i = 0; i < data.length; i++) {
      final value = _charValue(data[i]);
      sum += value * weights[i % 3];
    }
    return (sum % 10).toString();
  }

  static int _charValue(String char) {
    if (char == '<') return 0;
    final code = char.codeUnitAt(0);
    if (code >= 48 && code <= 57) {
      return code - 48;
    }
    if (code >= 65 && code <= 90) {
      return code - 55; // A=10
    }
    return 0;
  }

  static DateTime? _parseDate(String value, {bool preferPast = false}) {
    if (value.length != 6 || value.contains('<')) return null;
    final yy = int.tryParse(value.substring(0, 2));
    final mm = int.tryParse(value.substring(2, 4));
    final dd = int.tryParse(value.substring(4, 6));
    if (yy == null || mm == null || dd == null) return null;
    final now = DateTime.now();
    final twoDigitYear = yy;
    final fullYear = _resolveYear(
      twoDigitYear,
      now.year,
      preferPast: preferPast,
    );
    try {
      return DateTime.utc(fullYear, mm, dd);
    } catch (_) {
      return null;
    }
  }

  static int _resolveYear(
    int twoDigitYear,
    int pivotYear, {
    bool preferPast = false,
  }) {
    final pivotCentury = pivotYear ~/ 100;
    final fullYear = pivotCentury * 100 + twoDigitYear;
    if (preferPast && fullYear > pivotYear) {
      return fullYear - 100;
    }
    if (fullYear > pivotYear + 50) {
      return fullYear - 100;
    }
    if (fullYear < pivotYear - 50) {
      return fullYear + 100;
    }
    return fullYear;
  }

  static String _padRight(String input, int length) {
    if (input.length >= length) return input.substring(0, length);
    return input.padRight(length, '<');
  }
}

class MrzReviewForm extends StatefulWidget {
  const MrzReviewForm({
    super.key,
    required this.result,
    this.onSubmit,
    required this.countries,
  });

  final MrzResult result;
  final ValueChanged<MrzResult>? onSubmit;
  final List<PhoneCountry> countries;

  @override
  State<MrzReviewForm> createState() => _MrzReviewFormState();
}

class _MrzReviewFormState extends State<MrzReviewForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _documentNumberCtrl;
  late final TextEditingController _surnameCtrl;
  late final TextEditingController _givenNamesCtrl;
  late final TextEditingController _birthDateCtrl;
  late final TextEditingController _expiryDateCtrl;
  late final ValueNotifier<PhoneCountry?> _selectedCountry;
  late final ValueNotifier<PhoneCountry?> _selectedIssuingCountry;
  late final ValueNotifier<String> _sex;
  bool _expiryTooSoon = false;

  @override
  void initState() {
    super.initState();
    final r = widget.result;
    _documentNumberCtrl = TextEditingController(text: r.documentNumber);
    _surnameCtrl = TextEditingController(text: r.surnames);
    _givenNamesCtrl = TextEditingController(text: r.givenNames.join(' '));
    _birthDateCtrl = TextEditingController(text: _formatDate(r.birthDate));
    _expiryDateCtrl = TextEditingController(text: _formatDate(r.expiryDate));
    _expiryTooSoon = !_hasMinimumPassportValidity(r.expiryDate);
    _expiryDateCtrl.addListener(_handleExpiryChanged);
    _selectedCountry = ValueNotifier<PhoneCountry?>(
      _matchCountry(widget.countries, r.nationality),
    );
    _selectedIssuingCountry = ValueNotifier<PhoneCountry?>(
      _matchCountry(widget.countries, r.issuingCountry),
    );
    _sex = ValueNotifier<String>(_normalizeSex(r.sex));
  }

  @override
  void dispose() {
    _documentNumberCtrl.dispose();
    _surnameCtrl.dispose();
    _givenNamesCtrl.dispose();
    _birthDateCtrl.dispose();
    _expiryDateCtrl.removeListener(_handleExpiryChanged);
    _expiryDateCtrl.dispose();
    _selectedCountry.dispose();
    _selectedIssuingCountry.dispose();
    _sex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final validity = widget.result.validity;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CountrySelectorField(
            label: 'Issuing country',
            placeholder: 'Select issuing country',
            countries: widget.countries,
            selection: _selectedIssuingCountry,
            mrzCode: widget.result.issuingCountry,
          ),
          const SizedBox(height: 12),
          _CountrySelectorField(
            label: 'Nationality',
            placeholder: 'Select nationality',
            countries: widget.countries,
            selection: _selectedCountry,
            mrzCode: widget.result.nationality,
          ),
          const SizedBox(height: 16),

          _buildTextField(
            label: 'Passport number',
            controller: _documentNumberCtrl,
            suffix: validity.documentNumber ? null : _errorIcon(context),
          ),

          _buildTextField(label: 'Surname', controller: _surnameCtrl),
          _buildTextField(label: 'name', controller: _givenNamesCtrl),
          _buildTextField(
            label: 'Birth date (YYYY-MM-DD)',
            controller: _birthDateCtrl,
            readOnly: true,
            keyboardType: TextInputType.none,
            onTap: () => _pickBirthDate(context),
            suffix: validity.birthDate
                ? _calendarIcon(context)
                : _errorIcon(context),
          ),
          _buildTextField(
            label: 'Expiry date (YYYY-MM-DD)',
            controller: _expiryDateCtrl,
            readOnly: true,
            keyboardType: TextInputType.none,
            onTap: () => _pickExpiryDate(context),
            suffix: validity.expiryDate && !_expiryTooSoon
                ? _calendarIcon(context)
                : _errorIcon(context),
            errorText: _expiryTooSoon
                ? 'Passport expires within six months. Confirm the details before continuing.'
                : null,
          ),
          const SizedBox(height: 12),
          _SexSelector(sex: _sex),
          const SizedBox(height: 16),
          GradientButton(
            enabled: true,
            isLoading: false,
            onTap: _submit,
            text: 'Confirm details',
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    Widget? suffix,
    String? errorText,
    bool readOnly = false,
    VoidCallback? onTap,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        readOnly: readOnly,
        keyboardType: keyboardType,
        onTap: () {
          if (readOnly) {
            FocusScope.of(context).requestFocus(FocusNode());
            onTap?.call();
          }
        },
        decoration: InputDecoration(
          fillColor: Colors.transparent,
          labelText: label,
          suffixIcon: suffix,
          errorText: errorText,
        ),
      ),
    );
  }

  Widget _errorIcon(BuildContext context) =>
      Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error);

  Widget _calendarIcon(BuildContext context) => Icon(
    Icons.calendar_today_outlined,
    color: Theme.of(context).colorScheme.primary,
  );

  String _formatDate(DateTime? value) {
    if (value == null) return '';
    return '${value.year.toString().padLeft(4, '0')}-'
        '${value.month.toString().padLeft(2, '0')}-'
        '${value.day.toString().padLeft(2, '0')}';
  }

  String _normalizeSex(String source) {
    final s = source.toUpperCase();
    if (s.startsWith('F')) return 'F';
    return 'M';
  }

  PhoneCountry? _matchCountry(List<PhoneCountry> list, String mrzCode) {
    final upper = mrzCode.toUpperCase();
    for (final country in list) {
      final passportCode = country.passportCode;
      if (passportCode != null && passportCode.toUpperCase() == upper) {
        return country;
      }
    }
    for (final country in list) {
      if (country.name.toUpperCase().startsWith(upper)) {
        return country;
      }
    }
    return null;
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final selected = _selectedCountry.value;
    final issuing = _selectedIssuingCountry.value;
    final rawExpiry = _expiryDateCtrl.text.trim();
    final parsedExpiry = _parseEditableDate(rawExpiry);
    final DateTime? expiryCandidate;
    if (parsedExpiry != null) {
      expiryCandidate = parsedExpiry;
    } else if (rawExpiry.isEmpty) {
      expiryCandidate = widget.result.expiryDate;
    } else {
      expiryCandidate = null;
    }

    final meetsPolicy = _hasMinimumPassportValidity(expiryCandidate);
    setState(() {
      _expiryTooSoon = !meetsPolicy;
    });
    if (!meetsPolicy) {
      _showExpiryWarning();
    }

    final updated = widget.result.copyWith(
      documentNumber: _documentNumberCtrl.text.trim(),
      issuingCountry: issuing?.passportCode ?? widget.result.issuingCountry,
      nationality: selected?.passportCode ?? widget.result.nationality,
      surnames: _surnameCtrl.text.trim(),
      givenNames: _givenNamesCtrl.text
          .split(RegExp(r'\s+'))
          .where((element) => element.trim().isNotEmpty)
          .toList(),
      birthDate:
          _parseEditableDate(_birthDateCtrl.text.trim()) ??
          widget.result.birthDate,
      expiryDate: expiryCandidate,
      sex: _sex.value,
      optionalData: '',
    );
    widget.onSubmit?.call(updated);
  }

  DateTime? _parseEditableDate(String input) {
    if (input.isEmpty) return null;
    try {
      return DateTime.parse(input);
    } catch (_) {
      return null;
    }
  }

  void _handleExpiryChanged() {
    final rawExpiry = _expiryDateCtrl.text.trim();
    final parsedExpiry = _parseEditableDate(rawExpiry);
    final DateTime? expiryCandidate;
    if (parsedExpiry != null) {
      expiryCandidate = parsedExpiry;
    } else if (rawExpiry.isEmpty) {
      expiryCandidate = widget.result.expiryDate;
    } else {
      expiryCandidate = null;
    }
    final tooSoon = !_hasMinimumPassportValidity(expiryCandidate);
    if (_expiryTooSoon != tooSoon) {
      setState(() {
        _expiryTooSoon = tooSoon;
      });
    }
  }

  Future<void> _pickBirthDate(BuildContext context) async {
    final now = DateTime.now();
    final existing =
        _parseEditableDate(_birthDateCtrl.text.trim()) ??
        widget.result.birthDate ??
        now.subtract(const Duration(days: 365 * 25));
    final initial = existing.isAfter(now) ? now : existing;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null) {
      _birthDateCtrl.text = _formatDate(picked);
    }
  }

  Future<void> _pickExpiryDate(BuildContext context) async {
    final now = DateTime.now();
    final existing =
        _parseEditableDate(_expiryDateCtrl.text.trim()) ??
        widget.result.expiryDate ??
        now.add(const Duration(days: 365 * 5));
    final minDate = now;
    final maxDate = now.add(const Duration(days: 365 * 20));
    DateTime initial = existing;
    if (initial.isBefore(minDate)) {
      initial = minDate;
    } else if (initial.isAfter(maxDate)) {
      initial = maxDate;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: maxDate,
    );
    if (picked != null) {
      _expiryDateCtrl.text = _formatDate(picked);
    }
  }

  void _showExpiryWarning() {
    AppSnackBar.show(
      context,
      message:
          'Passport expires within six months. You can continue after reviewing the details.',
      icon: Icons.warning_amber_rounded,
    );
  }
}

class _CountrySelectorField extends StatelessWidget {
  const _CountrySelectorField({
    required this.countries,
    required this.selection,
    required this.mrzCode,
    required this.label,
    required this.placeholder,
  });

  final List<PhoneCountry> countries;
  final ValueNotifier<PhoneCountry?> selection;
  final String mrzCode;
  final String label;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PhoneCountry?>(
      valueListenable: selection,
      builder: (context, selected, _) {
        final theme = Theme.of(context);
        final displayFlag = selected?.flag ?? '🌐';
        final displayName = selected?.name ?? placeholder;
        final passportCode = selected?.passportCode;
        final subtitle = selected == null
            ? 'MRZ: $mrzCode'
            : (passportCode ?? 'MRZ: $mrzCode');

        return OpenContainer(
          middleColor: Colors.transparent,
          closedElevation: 0,
          openElevation: 0,
          closedColor: Colors.transparent,
          openColor: Colors.transparent,
          closedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          openShape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          transitionDuration: const Duration(milliseconds: 260),
          closedBuilder: (context, action) {
            return Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: InputDecorator(
                isEmpty: selected == null,
                decoration: InputDecoration(
                  labelText: label,
                  fillColor: Colors.transparent,
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: theme.dividerColor.withValues(alpha: 0.4),
                    ),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                child: Row(
                  children: [
                    Text(displayFlag, style: const TextStyle(fontSize: 18)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            subtitle,
                            style: context.textStyle.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            );
          },
          openBuilder: (context, action) {
            return _CountrySelectorSheet(
              countries: countries,
              selected: selection.value,
              onSelected: (country) {
                selection.value = country;
                Navigator.of(context).pop();
              },
            );
          },
        );
      },
    );
  }
}

class _CountrySelectorSheet extends StatefulWidget {
  const _CountrySelectorSheet({
    required this.countries,
    required this.selected,
    required this.onSelected,
  });

  final List<PhoneCountry> countries;
  final PhoneCountry? selected;
  final ValueChanged<PhoneCountry> onSelected;

  @override
  State<_CountrySelectorSheet> createState() => _CountrySelectorSheetState();
}

class _CountrySelectorSheetState extends State<_CountrySelectorSheet> {
  late final List<PhoneCountryGroup> _groups = _groupPassportCountries(
    widget.countries,
  );
  late final List<PhoneCountry> _allCountries = _groups
      .expand((group) => group.countries)
      .toList(growable: false);
  String query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lowerQuery = query.toLowerCase();
    final bool isSearching = lowerQuery.isNotEmpty;
    final List<PhoneCountry> filtered = isSearching
        ? _allCountries.where((country) {
            final nameMatch = country.name.toLowerCase().contains(lowerQuery);
            final passportMatch =
                country.passportCode?.toLowerCase().contains(lowerQuery) ??
                false;
            final dialMatch = country.code.contains(query);
            return nameMatch || passportMatch || dialMatch;
          }).toList()
        : const [];

    return Material(
      color: theme.scaffoldBackgroundColor,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: Icon(
                      Platform.isIOS ? Icons.arrow_back_ios : Icons.arrow_back,
                    ),
                  ),
                  3.horizontalSpace,
                  Expanded(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: 'Search country or code',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () => setState(() => query = ''),
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                          horizontal: 12,
                        ),
                      ),
                      onChanged: (t) => setState(() => query = t),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: isSearching
                  ? _CountryListView(
                      countries: filtered,
                      selected: widget.selected,
                      onSelected: widget.onSelected,
                    )
                  : _GroupedCountryListView(
                      groups: _groups,
                      selected: widget.selected,
                      onSelected: widget.onSelected,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountryListView extends StatelessWidget {
  const _CountryListView({
    required this.countries,
    required this.selected,
    required this.onSelected,
  });

  final List<PhoneCountry> countries;
  final PhoneCountry? selected;
  final ValueChanged<PhoneCountry> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final divider = Divider(
      height: 0,
      indent: 64,
      endIndent: 16,
      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.08),
    );

    return ListView.separated(
      itemCount: countries.length,
      separatorBuilder: (context, index) => divider,
      itemBuilder: (context, index) {
        final country = countries[index];
        return _CountryTile(
          country: country,
          isSelected: selected?.code == country.code,
          onTap: () {
            HapticFeedback.selectionClick();
            onSelected(country);
          },
        );
      },
    );
  }
}

class _GroupedCountryListView extends StatelessWidget {
  const _GroupedCountryListView({
    required this.groups,
    required this.selected,
    required this.onSelected,
  });

  final List<PhoneCountryGroup> groups;
  final PhoneCountry? selected;
  final ValueChanged<PhoneCountry> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      children: [
        for (final group in groups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Text(
              group.label,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          for (var i = 0; i < group.countries.length; i++) ...[
            _CountryTile(
              country: group.countries[i],
              isSelected: selected?.code == group.countries[i].code,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(group.countries[i]);
              },
            ),
            if (i != group.countries.length - 1)
              Divider(
                height: 0,
                indent: 64,
                endIndent: 16,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.08),
              ),
          ],
        ],
      ],
    );
  }
}

class _CountryTile extends StatelessWidget {
  const _CountryTile({
    required this.country,
    required this.isSelected,
    required this.onTap,
  });

  final PhoneCountry country;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = country.passportCode != null
        ? 'MRZ: ${country.passportCode}'
        : null;

    return ListTile(
      leading: Text(country.flag, style: const TextStyle(fontSize: 26)),
      title: Text(
        country.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            )
          : null,
      trailing: isSelected
          ? Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary)
          : null,
      onTap: onTap,
    );
  }
}

List<PhoneCountryGroup> _groupPassportCountries(List<PhoneCountry> source) {
  if (source.isEmpty) return const [];

  final codes = source.map((c) => c.code).toSet();
  final seen = <String>{};

  final grouped = phoneCountryGroups
      .map((group) {
        final filtered = group.countries
            .where((country) => codes.contains(country.code))
            .toList(growable: false);
        if (filtered.isEmpty) return null;
        seen.addAll(filtered.map((c) => c.code));
        return PhoneCountryGroup(group.label, filtered);
      })
      .whereType<PhoneCountryGroup>()
      .toList(growable: true);

  final remaining = source
      .where((country) => !seen.contains(country.code))
      .toList(growable: false);
  if (remaining.isNotEmpty) {
    final sorted = List<PhoneCountry>.of(remaining)
      ..sort((a, b) => a.name.compareTo(b.name));
    grouped.add(PhoneCountryGroup('Other', sorted));
  }

  return List.unmodifiable(grouped);
}

class _SexSelector extends StatelessWidget {
  const _SexSelector({required this.sex});

  final ValueNotifier<String> sex;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: sex,
      builder: (context, value, _) {
        final isMale = value == 'M';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sex', style: context.textStyle.bodyMedium),
            const SizedBox(height: 8),
            SexSegmentedControl(
              value: isMale ? 'M' : 'F',
              onChanged: (newValue) => sex.value = newValue,
            ),
          ],
        );
      },
    );
  }
}
