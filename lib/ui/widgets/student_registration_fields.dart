import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';

class StudentRegistrationInput {
  StudentRegistrationInput([Student? student])
    : sr = TextEditingController(text: student?.srCode),
      program = TextEditingController(text: student?.program),
      sections = TextEditingController(text: student?.section) {
    final saved = student?.nameParts;
    final words = student?.fullName.trim().split(RegExp(r'\s+')) ?? [];
    first.text =
        saved?.first ??
        (words.length > 1
            ? words.take(words.length - 1).join(' ')
            : words.join());
    last.text = saved?.last ?? (words.length > 1 ? words.last : '');
    middle.text = saved?.middleInitial ?? '';
    suffix.text = saved?.suffix ?? '';
  }

  final TextEditingController sr;
  final TextEditingController program;
  final TextEditingController sections;
  final first = TextEditingController();
  final middle = TextEditingController();
  final last = TextEditingController();
  final suffix = TextEditingController();

  StudentName get name {
    final initial = middle.text.trim().replaceFirst(RegExp(r'\.$'), '');
    return StudentName(
      first: first.text.trim(),
      last: last.text.trim(),
      middleInitial: initial.isEmpty ? '' : '${initial.toUpperCase()}.',
      suffix: suffix.text.trim(),
    );
  }

  String get section => parseStudentSections(sections.text).join(', ');

  String? validateIdentity() {
    final parts = name;
    if (parts.first.isEmpty || parts.last.isEmpty) {
      return 'Enter the student’s first and last name.';
    }
    if (parts.middleInitial.isNotEmpty &&
        !RegExp(r'^\p{L}\.$', unicode: true).hasMatch(parts.middleInitial)) {
      return 'Enter one letter for the middle initial.';
    }
    if (parts.fullName.length > 100) {
      return 'Shorten the student’s name.';
    }
    return null;
  }

  String? validate(String programValue) {
    final parts = name;
    if ([
      sr.text.trim(),
      parts.first,
      parts.last,
      programValue,
      section,
    ].any((field) => field.isEmpty)) {
      return 'Complete the required fields.';
    }
    if (!RegExp(r'^\d{2}-\d{5}$')
        .hasMatch(TapTrackRepository.normalizeSrCode(sr.text))) {
      return 'Enter the SR code like 24-12345.';
    }
    if (parts.middleInitial.isNotEmpty &&
        !RegExp(r'^\p{L}\.$', unicode: true).hasMatch(parts.middleInitial)) {
      return 'Enter one letter for the middle initial.';
    }
    if (parts.fullName.length > 100 || section.length > 256) {
      return 'Shorten the name or section list.';
    }
    return null;
  }

  void dispose() {
    for (final field in [sr, first, middle, last, suffix, program, sections]) {
      field.dispose();
    }
  }
}

class StudentRegistrationFields extends StatelessWidget {
  const StudentRegistrationFields({
    super.key,
    required this.input,
    required this.keyPrefix,
    this.showProgram = true,
  });

  final StudentRegistrationInput input;
  final String keyPrefix;
  final bool showProgram;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      buildStudentField(
        context,
        keyPrefix: keyPrefix,
        fieldKey: 'sr',
        title: 'SR code',
        placeholder: '24-00001',
        controller: input.sr,
        maxLength: 40,
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: buildStudentField(
              context,
              keyPrefix: keyPrefix,
              fieldKey: 'first',
              title: 'First name',
              placeholder: 'Juan',
              controller: input.first,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: buildStudentField(
              context,
              keyPrefix: keyPrefix,
              fieldKey: 'middle',
              title: 'M.I.',
              placeholder: 'A.',
              controller: input.middle,
              maxLength: 3,
            ),
          ),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 7,
            child: buildStudentField(
              context,
              keyPrefix: keyPrefix,
              fieldKey: 'last',
              title: 'Last name',
              placeholder: 'Dela Cruz',
              controller: input.last,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: buildStudentField(
              context,
              keyPrefix: keyPrefix,
              fieldKey: 'suffix',
              title: 'Suffix',
              placeholder: 'Jr.',
              controller: input.suffix,
              maxLength: 12,
            ),
          ),
        ],
      ),
      if (showProgram)
        buildStudentField(
          context,
          keyPrefix: keyPrefix,
          fieldKey: 'prog',
          title: 'Program',
          placeholder: 'BS Computer Science',
          controller: input.program,
        ),
      buildStudentField(
        context,
        keyPrefix: keyPrefix,
        fieldKey: 'section',
        title: 'Section',
        placeholder: 'CS 3103, IT 1105',
        controller: input.sections,
        maxLength: 256,
        helper: 'Separate multiple sections with commas.',
        isLast: true,
      ),
    ],
  );

  static Widget buildStudentField(
    BuildContext context, {
    required String keyPrefix,
    required String fieldKey,
    required String title,
    required String placeholder,
    required TextEditingController controller,
    String? helper,
    int maxLength = 100,
    bool isLast = false,
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelLarge?.copyWith(
              fontSize: compact ? 12 : 13,
            ),
          ),
          SizedBox(height: compact ? 5 : 6),
          Semantics(
            label: title,
            child: TextField(
              key: Key('${keyPrefix}_${fieldKey}_field'),
              controller: controller,
              maxLength: maxLength,
              textInputAction: isLast
                  ? TextInputAction.done
                  : TextInputAction.next,
              textCapitalization: fieldKey == 'sr'
                  ? TextCapitalization.none
                  : TextCapitalization.words,
              decoration: InputDecoration(
                isDense: compact,
                contentPadding: compact
                    ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                    : null,
                hintText: placeholder,
                hintStyle: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant.withValues(
                    alpha: 0.64,
                  ),
                ),
                helperText: helper,
                counterText: '',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
