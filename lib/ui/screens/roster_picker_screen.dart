import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/ui/widgets/student_section_details.dart';

class RosterPickerScreen extends StatefulWidget {
  const RosterPickerScreen({
    super.key,
    required this.repository,
    required this.course,
  });

  final TapTrackRepository repository;
  final Course course;

  @override
  State<RosterPickerScreen> createState() => _RosterPickerScreenState();
}

class _RosterPickerScreenState extends State<RosterPickerScreen> {
  late final Future<List<Student>> _available = _loadStudents();
  final _selected = <String>{};
  String _query = '';
  String _sectionFilter = '';
  bool _saving = false;

  Future<List<Student>> _loadStudents() async {
    final repository = widget.repository;
    final enrolled = await repository.listStudentsByCourse(widget.course.id);
    final enrolledIds = enrolled.map((student) => student.id).toSet();
    final students = await repository.listStudents();
    return students
        .where((student) => !enrolledIds.contains(student.id))
        .toList();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final students = await _available;
      if (!mounted) return;
      final needsCheck = students.any(
        (student) =>
            _selected.contains(student.id) && student.sections.length > 1,
      );
      if (needsCheck) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Verify class membership'),
            content: const Text(
              'Your selection includes students with multiple sections. Confirm they belong in this class.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm and add'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (confirmed != true) {
          setState(() => _saving = false);
          return;
        }
      }
      await widget.repository.enrollStudents(widget.course.id, _selected);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add students. Try again.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add students')),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search by name or SR code',
              ),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Student>>(
                future: _available,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Could not load students.'),
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final students = snapshot.data!;
                  if (students.isEmpty) {
                    return const Center(
                      child: Text(
                        'No students to add. Registered students appear here after syncing.',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return _studentList(students);
                },
              ),
            ),
            FilledButton(
              onPressed: _saving || _selected.isEmpty ? null : _save,
              child: Text(
                _selected.isEmpty
                    ? 'Add students'
                    : 'Add selected (${_selected.length})',
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _studentList(List<Student> students) {
    final sections = <String, String>{};
    for (final student in students) {
      for (final section in student.sections) {
        sections.putIfAbsent(studentSectionKey(section), () => section);
      }
    }
    final sectionKeys = sections.keys.toList()..sort();
    final matching = students.where((student) {
      final matchesSearch =
          student.fullName.toLowerCase().contains(_query) ||
          student.srCode.toLowerCase().contains(_query);
      final matchesSection =
          _sectionFilter.isEmpty ||
          student.sections.any(
            (section) => studentSectionKey(section) == _sectionFilter,
          );
      return matchesSearch && matchesSection;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sectionKeys.isNotEmpty) ...[
          Text('Section', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            initialValue: _sectionFilter,
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: '', child: Text('All sections')),
              for (final key in sectionKeys)
                DropdownMenuItem(
                  value: key,
                  child: Text(sections[key]!, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _saving
                ? null
                : (value) {
                    setState(() => _sectionFilter = value ?? '');
                  },
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: matching.isEmpty
              ? const Center(child: Text('No matching students.'))
              : ListView.builder(
                  itemCount: matching.length,
                  itemBuilder: (context, index) {
                    final student = matching[index];
                    return CheckboxListTile(
                      title: Text(student.fullName),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(student.srCode),
                          StudentSectionDetails(student: student),
                        ],
                      ),
                      value: _selected.contains(student.id),
                      onChanged: _saving
                          ? null
                          : (checked) {
                              setState(() {
                                if (checked == true) {
                                  _selected.add(student.id);
                                } else {
                                  _selected.remove(student.id);
                                }
                              });
                            },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
