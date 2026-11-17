import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';

/// Saved A4 attendance sheets list with instant offline preview and share actions.
class PdfsScreen extends StatefulWidget {
  const PdfsScreen({
    super.key,
    required this.repository,
    required this.professor,
  });

  final TapTrackRepository repository;
  final Professor professor;

  @override
  State<PdfsScreen> createState() => _PdfsScreenState();
}

class _PdfsScreenState extends State<PdfsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _loading = true;
  List<StoredSessionReport> _reports = const [];

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    final list = await widget.repository.listAllClosedSessionsWithCourse(
      widget.professor.id,
    );
    if (!mounted) return;
    setState(() {
      _reports = list;
      _loading = false;
    });
  }

  Future<Uint8List?> _loadLogo() async {
    try {
      final data = await rootBundle.load('assets/images/bsu_logo.jpg');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _preview(StoredSessionReport report) async {
    final logs = await widget.repository.listSessionLogs(report.session.id);
    final logo = await _loadLogo();
    final bytes = await AttendancePdfService.buildAttendancePdfBytes(
      course: report.course,
      professor: widget.professor,
      session: report.session,
      logs: logs,
      logoBytes: logo,
    );
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> _share(StoredSessionReport report) async {
    var path = report.session.pdfPath;
    if (path == null || !await File(path).exists()) {
      final logs = await widget.repository.listSessionLogs(report.session.id);
      final logo = await _loadLogo();
      path = await AttendancePdfService.saveSessionPdf(
        course: report.course,
        professor: widget.professor,
        session: report.session,
        logs: logs,
        logoBytes: logo,
      );
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        text: '${report.course.displayLabel} Attendance Sheet',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final q = _query.trim().toLowerCase();
    final visible = q.isEmpty
        ? _reports
        : _reports
              .where(
                (r) =>
                    r.course.code.toLowerCase().contains(q) ||
                    r.course.section.toLowerCase().contains(q) ||
                    r.course.title.toLowerCase().contains(q),
              )
              .toList();

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
        children: [
          Text(
            'Attendance PDFs',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Generated A4 sheets stored on this device',
            style: TextStyle(color: tt.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          Container(
            height: 46,
            decoration: BoxDecoration(
              color: tt.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: tt.textMuted, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: const InputDecoration(
                      hintText: 'Filter by course or section',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visible.isEmpty)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: tt.surfaceElevated,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'No closed attendance PDFs yet. End an active session to save its PDF report.',
                style: TextStyle(color: tt.textSecondary, fontSize: 13),
              ),
            )
          else
            for (final report in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tt.surfaceElevated,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: report.course.colorToken.tintColor
                              .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.description_rounded,
                          color: report.course.colorToken.tintColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              report.course.displayLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_dateLabel(report.session.startedAt)} • P ${report.presentCount} / L ${report.lateCount} / A ${report.absentCount}',
                              style: TextStyle(
                                color: tt.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Preview PDF',
                        icon: const Icon(Icons.visibility_rounded, size: 20),
                        onPressed: () => _preview(report),
                      ),
                      IconButton(
                        tooltip: 'Share PDF',
                        icon: const Icon(Icons.ios_share_rounded, size: 20),
                        onPressed: () => _share(report),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  static String _dateLabel(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
