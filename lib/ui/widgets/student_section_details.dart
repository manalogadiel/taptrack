import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';

class StudentSectionDetails extends StatelessWidget {
  const StudentSectionDetails({super.key, required this.student});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final sections = student.sections;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (sections.isNotEmpty) Text(sections.join(', ')),
        if (sections.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text('Multiple sections. Verify class membership.'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
