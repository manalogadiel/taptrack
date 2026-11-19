import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';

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
                labelText: 'Search by name or SR code',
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
                  final matching = students.where((student) {
                    return student.fullName.toLowerCase().contains(_query) ||
                        student.srCode.toLowerCase().contains(_query);
                  }).toList();
                  if (matching.isEmpty) {
                    return Center(
                      child: Text(
                        students.isEmpty
                            ? 'No students to add. Students appear here after registering their school ID and syncing.'
                            : 'No matching students.',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return ListView.builder(
                    itemCount: matching.length,
                    itemBuilder: (context, index) {
                      final student = matching[index];
                      return CheckboxListTile(
                        title: Text(student.fullName),
                        subtitle: Text(student.srCode),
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
                  );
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
}
