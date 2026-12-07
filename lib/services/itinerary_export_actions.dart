import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:printing/printing.dart';

import '../models/prototype_session.dart';
import 'itinerary_documents.dart';

abstract interface class ItineraryExportActions {
  Future<bool> saveMarkdown(PrototypeItinerary itinerary);

  Future<bool> savePdf(PrototypeItinerary itinerary);

  Future<bool> print(PrototypeItinerary itinerary);
}

class DeviceItineraryExportActions implements ItineraryExportActions {
  @override
  Future<bool> saveMarkdown(PrototypeItinerary itinerary) async {
    final uri = await FilePicker.saveFile(
      fileName: '${_safeName(itinerary.title)}.md',
      mimeType: 'text/markdown',
      bytes: Uint8List.fromList(
        utf8.encode(ItineraryDocuments.markdown(itinerary)),
      ),
      dialogTitle: '保存 Markdown 行程',
    );
    return uri != null;
  }

  @override
  Future<bool> savePdf(PrototypeItinerary itinerary) async {
    final bytes = await ItineraryDocuments.pdf(itinerary);
    final uri = await FilePicker.saveFile(
      fileName: '${_safeName(itinerary.title)}.pdf',
      mimeType: 'application/pdf',
      bytes: bytes,
      dialogTitle: '保存 PDF 行程',
    );
    return uri != null;
  }

  @override
  Future<bool> print(PrototypeItinerary itinerary) async {
    final bytes = await ItineraryDocuments.pdf(itinerary);
    return Printing.layoutPdf(
      name: '${_safeName(itinerary.title)}.pdf',
      onLayout: (_) async => bytes,
    );
  }

  String _safeName(String title) {
    final safeName = title.replaceAll(RegExp(r'[^\w\-\u4e00-\u9fff]+'), '_');
    return safeName.isEmpty ? '旅行行程' : safeName;
  }
}
