import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/utils/formatters.dart';
import '../data/models/orchid.dart';

enum LabelSizeOption {
  small50x30('50 x 30 mm (Tem nhỏ)', 50, 30),
  medium60x40('60 x 40 mm (Tem vừa)', 60, 40),
  large80x50('80 x 50 mm (Tem lớn)', 80, 50),
  a4Sheet('Khổ A4 (In máy in thường)', 210, 297);

  final String label;
  final double widthMm;
  final double heightMm;
  const LabelSizeOption(this.label, this.widthMm, this.heightMm);
}

class QrBarcodeService {
  /// Sinh ảnh QR Code dạng PNG sắc nét (chỉ chứa mã cây định danh duy nhất)
  Future<Uint8List> generateQrPngBytes(String maCay, {double size = 600}) async {
    final painter = QrPainter(
      data: maCay,
      version: QrVersions.auto,
      gapless: true,
      eyeStyle: const QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: Color(0xFF000000),
      ),
      dataModuleStyle: const QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: Color(0xFF000000),
      ),
    );
    final picData = await painter.toImageData(size, format: ui.ImageByteFormat.png);
    return picData!.buffer.asUint8List();
  }

  /// Lưu file QR PNG vào thư mục ứng dụng để chia sẻ hoặc in
  Future<File> saveQrPngToFile(String maCay) async {
    final bytes = await generateQrPngBytes(maCay);
    final dir = await getApplicationDocumentsDirectory();
    final qrDir = Directory(p.join(dir.path, 'qr_codes'));
    if (!await qrDir.exists()) {
      await qrDir.create(recursive: true);
    }
    final file = File(p.join(qrDir.path, '${maCay}_QR.png'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Xuất file PNG của Barcode Code 128 thông qua PDF render (hoạt động ổn định mọi thiết bị)
  Future<File> saveBarcodePngToFile(String maCay) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(240, 110, marginAll: 12),
        build: (ctx) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: maCay,
                width: 210,
                height: 65,
                drawText: true,
              ),
            ],
          ),
        ),
      ),
    );
    final pdfBytes = await doc.save();
    final raster = await Printing.raster(pdfBytes, pages: [0], dpi: 200).first;
    final pngBytes = await raster.toPng();

    final dir = await getApplicationDocumentsDirectory();
    final bcDir = Directory(p.join(dir.path, 'barcodes'));
    if (!await bcDir.exists()) {
      await bcDir.create(recursive: true);
    }
    final file = File(p.join(bcDir.path, '${maCay}_BC.png'));
    await file.writeAsBytes(pngBytes, flush: true);
    return file;
  }

  /// Tạo PDF tem nhãn chứa QR Code, Mã cây, Tên cây, Mã chậu và mở hộp thoại in Android
  Future<void> printOrchidLabel({
    required Orchid orchid,
    required LabelSizeOption sizeOption,
    bool includeBarcode = false,
  }) async {
    pw.Font? regularFont;
    pw.Font? boldFont;
    bool useUnicode = true;

    try {
      regularFont = await PdfGoogleFonts.robotoRegular();
      boldFont = await PdfGoogleFonts.robotoBold();
    } catch (_) {
      // Nếu mất mạng khi in lần đầu -> fallback chữ không dấu để không lỗi font
      useUnicode = false;
    }

    String safeText(String input) => useUnicode ? input : AppFormatters.removeDiacritics(input);

    final doc = pw.Document();
    final pageFormat = sizeOption == LabelSizeOption.a4Sheet
        ? PdfPageFormat.a4
        : PdfPageFormat(
            sizeOption.widthMm * PdfPageFormat.mm,
            sizeOption.heightMm * PdfPageFormat.mm,
            marginAll: 2.5 * PdfPageFormat.mm,
          );

    pw.Widget buildLabelCard(double width, double height) {
      final qrSide = (height * 0.72).clamp(45.0, 95.0);
      return pw.Container(
        width: width,
        height: height,
        padding: const pw.EdgeInsets.all(5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.green900, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.BarcodeWidget(
              barcode: pw.Barcode.qrCode(),
              data: orchid.qrCodeValue,
              width: qrSide,
              height: qrSide,
            ),
            pw.SizedBox(width: 6),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Text(
                    orchid.maCay,
                    style: pw.TextStyle(
                      font: boldFont,
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.green900,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    safeText(orchid.tenCay),
                    maxLines: 2,
                    overflow: pw.TextOverflow.clip,
                    style: pw.TextStyle(
                      font: boldFont,
                      fontSize: 8.5,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Chau: ${safeText(orchid.maChau)}',
                    style: pw.TextStyle(
                      font: regularFont,
                      fontSize: 8,
                    ),
                  ),
                  if (includeBarcode) ...[
                    pw.SizedBox(height: 3),
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.code128(),
                      data: orchid.maCay,
                      width: 90,
                      height: 18,
                      drawText: false,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (sizeOption == LabelSizeOption.a4Sheet) {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(12 * PdfPageFormat.mm),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'LST ORCHID MANAGER - TEM NHAN CAY LAN',
                style: pw.TextStyle(font: boldFont, fontSize: 12, color: PdfColors.green900),
              ),
              pw.SizedBox(height: 10),
              buildLabelCard(75 * PdfPageFormat.mm, 42 * PdfPageFormat.mm),
            ],
          ),
        ),
      );
    } else {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat,
          build: (ctx) => buildLabelCard(
            pageFormat.availableWidth,
            pageFormat.availableHeight,
          ),
        ),
      );
    }

    await Printing.layoutPdf(
      name: 'Tem_${orchid.maCay}.pdf',
      onLayout: (_) async => doc.save(),
    );
  }
}
