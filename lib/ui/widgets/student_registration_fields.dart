import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';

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
      _field(context, 'sr', 'SR code', '24-00001', input.sr, maxLength: 40),
      _field(context, 'first', 'First name', 'Juan', input.first),
      _field(
        context,
        'middle',
        'Middle initial (optional)',
        'A.',
        input.middle,
        maxLength: 3,
      ),
      _field(context, 'last', 'Last name', 'Dela Cruz', input.last),
      _field(
        context,
        'suffix',
        'Suffix (optional)',
        'Jr.',
        input.suffix,
        maxLength: 12,
      ),
      if (showProgram)
        _field(
          context,
          'prog',
          'Program',
          'BS Computer Science',
          input.program,
        ),
      _field(
        context,
        'section',
        'Section',
        'CS 3103, IT 1105',
        input.sections,
        maxLength: 256,
        helper: 'Separate multiple sections with commas.',
      ),
    ],
  );

  Widget _field(
    BuildContext context,
    String key,
    String title,
    String placeholder,
    TextEditingController controller, {
    String? helper,
    int maxLength = 100,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Semantics(
            label: title,
            child: TextField(
              key: Key('${keyPrefix}_${key}_field'),
              controller: controller,
              maxLength: maxLength,
              textInputAction: key == 'section'
                  ? TextInputAction.done
                  : TextInputAction.next,
              textCapitalization: key == 'sr'
                  ? TextCapitalization.none
                  : TextCapitalization.words,
              decoration: InputDecoration(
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
