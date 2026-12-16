import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../doctor/models/appointment.dart';
import '../models/doctor_diet_plan.dart';
import '../models/doctor_exercise_plan.dart';
import '../models/doctor_prescription.dart';

/// Builds and handles viewing, downloading, and sharing printable SYNCO
/// prescription PDFs from issued [DoctorPrescription] records.
class PrescriptionPdfService {
  const PrescriptionPdfService();

  static final PdfColor _syncoGreen = PdfColor.fromHex('#3F5E0E');
  static final PdfColor _syncoPink = PdfColor.fromHex('#F780AC');
  static final PdfColor _syncoPinkSoft = PdfColor.fromHex('#FFF0F5');
  static final PdfColor _syncoCream = PdfColor.fromHex('#FAF6F0');
  static final PdfColor _borderGrey = PdfColor.fromHex('#E0D8CE');
  static final PdfColor _textDark = PdfColor.fromHex('#222222');
  static final PdfColor _textMuted = PdfColor.fromHex('#5F5F5F');

  Future<pw.ThemeData?> _loadUnicodeTheme() async {
    try {
      final regular = await PdfGoogleFonts.notoSansRegular()
          .timeout(const Duration(seconds: 4));
      final bold = await PdfGoogleFonts.notoSansBold()
          .timeout(const Duration(seconds: 4));
      return pw.ThemeData.withFont(base: regular, bold: bold);
    } catch (_) {
      // Offline or test environment: fall back to default PDF font while using
      // WinAnsi-safe ASCII/drawn elements so no missing-glyph boxes appear.
      return null;
    }
  }

  Future<pw.MemoryImage?> _loadLogoImage() async {
    try {
      final data = await rootBundle.load('assets/images/app_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static String _cleanText(String raw) {
    if (raw.isEmpty) return '';
    // Normalize common Unicode punctuation to clean ASCII-safe equivalents
    // so even fallback Helvetica never renders missing-glyph boxes.
    return raw
        .replaceAll('\u2022', '-')
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u00B7', '|')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"')
        .replaceAll('\u2610', '[ ]')
        .replaceAll('\u2611', '[x]')
        .replaceAll('\u2713', 'OK')
        .trim();
  }

  static String? _formatDateValue(dynamic raw) {
    if (raw == null) return null;
    if (raw is DateTime) return DateFormat('d MMM y').format(raw);
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    final parsed = DoctorPrescription.parseTimestamp(raw) ?? DateTime.tryParse(str);
    if (parsed != null) return DateFormat('d MMM y').format(parsed);
    return _cleanText(str);
  }

  /// Generates A4 PDF bytes for an issued [prescription].
  /// Throws [StateError] if called with a non-issued (e.g. draft) prescription.
  Future<Uint8List> buildPdfBytes({
    required DoctorPrescription prescription,
    Appointment? appointment,
  }) async {
    if (!prescription.isIssued) {
      throw StateError('Cannot generate a PDF from a draft prescription.');
    }

    final theme = await _loadUnicodeTheme();
    final logo = await _loadLogoImage();
    final doc = pw.Document(theme: theme);

    final rxDateStr = _formatDateValue(
      prescription.prescriptionDate ?? prescription.createdAt,
    );
    final followUpStr = _formatDateValue(prescription.followUpDate);
    final patientName = _cleanText(
      prescription.patientName.isNotEmpty
          ? prescription.patientName
          : (appointment?.patientName ?? ''),
    );

    final apptDateStr = appointment != null
        ? (appointment.hasValidDate
            ? '${DateFormat('d MMM y').format(appointment.date)}'
                '${appointment.slot.isNotEmpty ? ' - ${appointment.slot}' : ''}'
            : 'Time to be confirmed')
        : null;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 34),
        header: (ctx) => _buildHeader(
          logo: logo,
          doctorName: _cleanText(prescription.doctorDisplayName),
          rxDateStr: rxDateStr,
          isFirstPage: ctx.pageNumber == 1,
        ),
        footer: (ctx) => _buildFooter(ctx),
        build: (ctx) {
          final widgets = <pw.Widget>[
            // Patient & Appointment Info Box
            _buildPatientBox(
              patientName: patientName,
              age: prescription.patientAge,
              gender: _cleanText(prescription.patientGender),
              apptDateStr: apptDateStr,
              modeName: appointment != null
                  ? _cleanText(appointment.modeName)
                  : null,
            ),
          ];

          if (prescription.diagnosis.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _buildTextSection(
                '1. Diagnosis',
                _cleanText(prescription.diagnosis),
              ),
            ]);
          }

          if (prescription.clinicalNotes.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _buildTextSection(
                '2. Clinical Notes',
                _cleanText(prescription.clinicalNotes),
              ),
            ]);
          }

          if (prescription.medications.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _sectionHeading('3. Medications'),
              pw.SizedBox(height: 6),
              _buildMedicationsTable(prescription.medications),
            ]);
          }

          if (prescription.investigations.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _sectionHeading('4. Investigations'),
              pw.SizedBox(height: 6),
              _buildInvestigationsTable(prescription.investigations),
            ]);
          }

          if (prescription.hasDietPlan) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _sectionHeading("5. Doctor's Diet Plan"),
              pw.SizedBox(height: 6),
              ..._buildDietPlanWidgets(prescription.dietPlan),
            ]);
          }

          if (prescription.hasExercisePlan) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _sectionHeading("6. Doctor's Exercise Plan"),
              pw.SizedBox(height: 6),
              ..._buildExercisePlanWidgets(prescription.exercisePlan),
            ]);
          }

          if (prescription.advice.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _buildTextSection(
                "7. Doctor's Advice",
                _cleanText(prescription.advice),
              ),
            ]);
          }

          if (followUpStr != null || prescription.followUpNotes.isNotEmpty) {
            widgets.addAll([
              pw.SizedBox(height: 14),
              _sectionHeading('8. Follow-Up'),
              pw.SizedBox(height: 4),
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: _syncoCream,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: _borderGrey, width: 0.7),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (followUpStr != null)
                      pw.Text(
                        'Follow-up Date: $followUpStr',
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: _textDark,
                        ),
                      ),
                    if (prescription.followUpNotes.isNotEmpty) ...[
                      if (followUpStr != null) pw.SizedBox(height: 3),
                      pw.Text(
                        _cleanText(prescription.followUpNotes),
                        style: pw.TextStyle(
                          fontSize: 10,
                          color: _textDark,
                          lineSpacing: 2.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ]);
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  pw.Widget _buildHeader({
    required pw.MemoryImage? logo,
    required String doctorName,
    required String? rxDateStr,
    required bool isFirstPage,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 12),
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: _syncoPink, width: 1.4),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (logo != null && isFirstPage) ...[
                pw.Image(logo, width: 32, height: 32),
                pw.SizedBox(width: 8),
              ],
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SYNCO',
                    style: pw.TextStyle(
                      fontSize: isFirstPage ? 19 : 13,
                      fontWeight: pw.FontWeight.bold,
                      color: _syncoGreen,
                    ),
                  ),
                  pw.Text(
                    'Medical Prescription & Wellness Plan',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      color: _textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                doctorName,
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _textDark,
                ),
              ),
              if (rxDateStr != null)
                pw.Text(
                  'Date: $rxDateStr',
                  style: pw.TextStyle(fontSize: 9.5, color: _textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context ctx) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      padding: const pw.EdgeInsets.only(top: 6),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _borderGrey, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'SYNCO Women\'s Health · Informational & Prescribed Care',
            style: pw.TextStyle(fontSize: 8.5, color: _textMuted),
          ),
          pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
              color: _textMuted,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPatientBox({
    required String patientName,
    required int? age,
    required String gender,
    required String? apptDateStr,
    required String? modeName,
  }) {
    final demo = [
      if (age != null) '$age yrs',
      if (gender.isNotEmpty) gender,
    ].join(' | ');

    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _syncoPinkSoft,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _syncoPink, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Patient Information',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _syncoGreen,
            ),
          ),
          pw.SizedBox(height: 5),
          if (patientName.isNotEmpty) _kv('Patient', patientName),
          if (demo.isNotEmpty) _kv('Age / Gender', demo),
          if (apptDateStr != null) _kv('Appointment', apptDateStr),
          if (modeName != null && modeName.isNotEmpty) _kv('Mode', modeName),
        ],
      ),
    );
  }

  pw.Widget _sectionHeading(String title) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.only(bottom: 3),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _borderGrey, width: 0.6)),
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 11.5,
          fontWeight: pw.FontWeight.bold,
          color: _syncoGreen,
        ),
      ),
    );
  }

  pw.Widget _buildTextSection(String title, String body) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _sectionHeading(title),
        pw.SizedBox(height: 5),
        pw.Text(
          body,
          style: pw.TextStyle(
            fontSize: 10,
            color: _textDark,
            lineSpacing: 2.5,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildMedicationsTable(List<PrescribedMedication> meds) {
    final rows = meds.map((m) {
      final instrParts = <String>[
        if (m.foodTiming.isNotEmpty) _cleanText(m.foodTiming),
        if (m.quantity.isNotEmpty) 'Qty: ${_cleanText(m.quantity)}',
        if (m.instructions.isNotEmpty) _cleanText(m.instructions),
      ];
      return [
        _cleanText(m.name),
        m.dosage.isNotEmpty ? _cleanText(m.dosage) : '-',
        m.route.isNotEmpty ? _cleanText(m.route) : '-',
        m.frequency.isNotEmpty ? _cleanText(m.frequency) : '-',
        m.duration.isNotEmpty ? _cleanText(m.duration) : '-',
        instrParts.isNotEmpty ? instrParts.join(' | ') : '-',
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: const [
        'Medicine',
        'Dosage',
        'Route',
        'Frequency',
        'Duration',
        'Instructions',
      ],
      data: rows,
      border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
      headerStyle: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: _syncoGreen,
      ),
      headerDecoration: pw.BoxDecoration(color: _syncoCream),
      cellStyle: pw.TextStyle(fontSize: 8.8, color: _textDark),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.0),
        1: pw.FlexColumnWidth(1.2),
        2: pw.FlexColumnWidth(1.0),
        3: pw.FlexColumnWidth(1.3),
        4: pw.FlexColumnWidth(1.1),
        5: pw.FlexColumnWidth(2.2),
      },
    );
  }

  pw.Widget _buildInvestigationsTable(List<PrescribedInvestigation> invs) {
    final rows = invs.map((inv) {
      return [
        _cleanText(inv.testName),
        inv.category.isNotEmpty ? _cleanText(inv.category) : '-',
        inv.priority.isNotEmpty ? _cleanText(inv.priority) : '-',
        inv.fastingRequired ? 'Yes' : 'No',
        inv.instructions.isNotEmpty ? _cleanText(inv.instructions) : '-',
      ];
    }).toList();

    return pw.TableHelper.fromTextArray(
      headers: const ['Test', 'Category', 'Priority', 'Fasting', 'Instructions'],
      data: rows,
      border: pw.TableBorder.all(color: _borderGrey, width: 0.6),
      headerStyle: pw.TextStyle(
        fontSize: 9,
        fontWeight: pw.FontWeight.bold,
        color: _syncoGreen,
      ),
      headerDecoration: pw.BoxDecoration(color: _syncoCream),
      cellStyle: pw.TextStyle(fontSize: 8.8, color: _textDark),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(1.3),
        2: pw.FlexColumnWidth(1.0),
        3: pw.FlexColumnWidth(0.8),
        4: pw.FlexColumnWidth(2.2),
      },
    );
  }

  List<pw.Widget> _buildDietPlanWidgets(DoctorDietPlan diet) {
    final out = <pw.Widget>[];
    final startStr = _formatDateValue(diet.startDate);
    final endStr = _formatDateValue(diet.endDate);
    if (startStr != null || endStr != null) {
      out.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Text(
            'Duration: ${startStr ?? '-'} to ${endStr ?? '-'}',
            style: pw.TextStyle(fontSize: 9.5, color: _textMuted),
          ),
        ),
      );
    }

    for (final sec in diet.orderedNonEmptyMeals) {
      out.add(
        pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(bottom: 7),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: _syncoCream,
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: _borderGrey, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                _cleanText(sec.mealSection),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _syncoGreen,
                ),
              ),
              pw.SizedBox(height: 4),
              for (final item in sec.items) ...[
                pw.Text(
                  item.quantity.isNotEmpty
                      ? '- ${_cleanText(item.foodName)} (${_cleanText(item.quantity)})'
                      : '- ${_cleanText(item.foodName)}',
                  style: pw.TextStyle(
                    fontSize: 9.5,
                    fontWeight: pw.FontWeight.bold,
                    color: _textDark,
                  ),
                ),
                if (item.instructions.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 10, top: 1),
                    child: pw.Text(
                      'Instructions: ${_cleanText(item.instructions)}',
                      style: pw.TextStyle(fontSize: 9, color: _textMuted),
                    ),
                  ),
                if (item.alternatives.isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 10, top: 1),
                    child: pw.Text(
                      'Alternatives: ${_cleanText(item.alternatives)}',
                      style: pw.TextStyle(fontSize: 9, color: _syncoGreen),
                    ),
                  ),
                pw.SizedBox(height: 3),
              ],
            ],
          ),
        ),
      );
    }

    if (diet.restrictions.isNotEmpty) {
      out.add(_kv('Restrictions', diet.restrictions.map(_cleanText).join(', ')));
    }
    if (diet.foodsToAvoid.isNotEmpty) {
      out.add(
        _kv('Foods to Avoid', diet.foodsToAvoid.map(_cleanText).join(', ')),
      );
    }
    if (diet.hydrationGuidance.isNotEmpty) {
      out.add(_kv('Hydration', _cleanText(diet.hydrationGuidance)));
    }
    if (diet.generalAdvice.isNotEmpty) {
      out.add(_kv('General Advice', _cleanText(diet.generalAdvice)));
    }

    return out;
  }

  List<pw.Widget> _buildExercisePlanWidgets(DoctorExercisePlan plan) {
    final out = <pw.Widget>[];
    final startStr = _formatDateValue(plan.startDate);
    final endStr = _formatDateValue(plan.endDate);
    if (startStr != null || endStr != null) {
      out.add(
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 6),
          child: pw.Text(
            'Duration: ${startStr ?? '-'} to ${endStr ?? '-'}',
            style: pw.TextStyle(fontSize: 9.5, color: _textMuted),
          ),
        ),
      );
    }

    for (final ex in plan.exercises) {
      out.add(
        pw.Container(
          width: double.infinity,
          margin: const pw.EdgeInsets.only(bottom: 7),
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            color: _syncoCream,
            borderRadius: pw.BorderRadius.circular(5),
            border: pw.Border.all(color: _borderGrey, width: 0.5),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                _cleanText(ex.name),
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _syncoGreen,
                ),
              ),
              pw.SizedBox(height: 3),
              if (ex.duration.isNotEmpty)
                _kv('Duration', _cleanText(ex.duration)),
              if (ex.sets != null) _kv('Sets', '${ex.sets}'),
              if (ex.repetitions != null)
                _kv('Repetitions', '${ex.repetitions}'),
              if (ex.frequency.isNotEmpty)
                _kv('Frequency', _cleanText(ex.frequency)),
              if (ex.daysPerWeek != null)
                _kv('Days / Week', '${ex.daysPerWeek}'),
              if (ex.restDays.isNotEmpty)
                _kv('Rest Days', ex.restDays.map(_cleanText).join(', ')),
              if (ex.instructions.isNotEmpty)
                _kv('Instructions', _cleanText(ex.instructions)),
            ],
          ),
        ),
      );
    }

    if (plan.notes.isNotEmpty) {
      out.add(_kv('Plan Notes', _cleanText(plan.notes)));
    }
    return out;
  }

  pw.Widget _kv(String k, String v) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 2.5),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 88,
            child: pw.Text(
              '$k:',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _textDark,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              v,
              style: pw.TextStyle(
                fontSize: 9.5,
                color: _textDark,
                lineSpacing: 2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> viewPdf({
    required BuildContext context,
    required DoctorPrescription prescription,
    Appointment? appointment,
  }) async {
    final url = prescription.pdfUrl?.trim() ?? '';
    if (url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }

    final bytes = await buildPdfBytes(
      prescription: prescription,
      appointment: appointment,
    );
    await Printing.layoutPdf(
      name: 'SYNCO_Prescription_${prescription.id}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  Future<String> downloadPdf({
    required DoctorPrescription prescription,
    Appointment? appointment,
  }) async {
    final bytes = await buildPdfBytes(
      prescription: prescription,
      appointment: appointment,
    );
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/SYNCO_Prescription_${prescription.id}.pdf');
    await file.writeAsBytes(bytes, flush: true);
    await OpenFilex.open(file.path);
    return file.path;
  }

  Future<void> sharePdf({
    required DoctorPrescription prescription,
    Appointment? appointment,
  }) async {
    final bytes = await buildPdfBytes(
      prescription: prescription,
      appointment: appointment,
    );
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'SYNCO_Prescription_${prescription.id}.pdf',
    );
  }
}
