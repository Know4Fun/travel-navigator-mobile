import 'dart:typed_data';

import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/prototype_session.dart';

typedef ChineseFontLoader = Future<pw.Font> Function();

class ItineraryDocuments {
  static String markdown(PrototypeItinerary itinerary) {
    if (itinerary.markdownReport.isNotEmpty) {
      return itinerary.markdownReport;
    }

    final lines = <String>[
      '# ${itinerary.title}',
      '',
      '路线：${itinerary.route}',
      '天数：${itinerary.days.length} 天',
      '预计预算：¥${itinerary.estimatedTotalCny.toStringAsFixed(0)} / ¥${itinerary.totalBudgetCny.toStringAsFixed(0)}',
      '',
    ];
    for (final day in itinerary.days) {
      lines
        ..add('## ${day.dateLabel} · ${day.city}')
        ..add('${day.theme} · ${day.weather}')
        ..add('');
      for (final activity in day.activities) {
        lines.add(
          '- ${activity.time} ${activity.title}：${activity.details}（¥${activity.costCny.toStringAsFixed(0)}）',
        );
        if (activity.note.isNotEmpty) lines.add('  - ${activity.note}');
      }
      lines.add('');
    }
    if (itinerary.budgetBreakdown.isNotEmpty) {
      lines
        ..add('## 预算分项')
        ..addAll(
          itinerary.budgetBreakdown.entries.map(
            (entry) => '- ${entry.key}：¥${entry.value.toStringAsFixed(0)}',
          ),
        )
        ..add('');
    }
    if (itinerary.notices.isNotEmpty) {
      lines
        ..add('## 出行提醒')
        ..addAll(itinerary.notices.map((notice) => '- $notice'));
    }
    return '${lines.join('\n')}\n';
  }

  static Future<Uint8List> pdf(
    PrototypeItinerary itinerary, {
    ChineseFontLoader? loadChineseFont,
  }) async {
    final font = await (loadChineseFont ?? PdfGoogleFonts.notoSansSCRegular)();
    final document = pw.Document();
    final textStyle = pw.TextStyle(font: font, fontSize: 10, lineSpacing: 4);
    final headingStyle = pw.TextStyle(
      font: font,
      fontSize: 15,
      fontWeight: pw.FontWeight.bold,
    );

    document.addPage(
      pw.MultiPage(
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (context) => [
          pw.Text(itinerary.title, style: headingStyle),
          pw.SizedBox(height: 8),
          pw.Text('路线：${itinerary.route}', style: textStyle),
          pw.Text('天数：${itinerary.days.length} 天', style: textStyle),
          pw.Text(
            '预计预算：¥${itinerary.estimatedTotalCny.toStringAsFixed(0)} / ¥${itinerary.totalBudgetCny.toStringAsFixed(0)}',
            style: textStyle,
          ),
          pw.SizedBox(height: 18),
          for (final day in itinerary.days) ...[
            pw.Text('${day.dateLabel} · ${day.city}', style: headingStyle),
            pw.Text('${day.theme} · ${day.weather}', style: textStyle),
            pw.SizedBox(height: 6),
            for (final activity in day.activities) ...[
              pw.Text(
                '${activity.time}  ${activity.title}  ¥${activity.costCny.toStringAsFixed(0)}',
                style: pw.TextStyle(font: font, fontSize: 11),
              ),
              if (activity.details.isNotEmpty)
                pw.Text(activity.details, style: textStyle),
              if (activity.note.isNotEmpty)
                pw.Text('备注：${activity.note}', style: textStyle),
              pw.SizedBox(height: 6),
            ],
            pw.SizedBox(height: 10),
          ],
          pw.Text('预算分项', style: headingStyle),
          for (final entry in itinerary.budgetBreakdown.entries)
            pw.Text(
              '${entry.key}：¥${entry.value.toStringAsFixed(0)}',
              style: textStyle,
            ),
          pw.Text(
            '预计合计：¥${itinerary.estimatedTotalCny.toStringAsFixed(0)}',
            style: pw.TextStyle(font: font, fontSize: 11),
          ),
          if (itinerary.notices.isNotEmpty) ...[
            pw.SizedBox(height: 12),
            pw.Text('出行提醒', style: headingStyle),
            for (final notice in itinerary.notices)
              pw.Text('• $notice', style: textStyle),
          ],
        ],
      ),
    );
    return document.save();
  }
}
