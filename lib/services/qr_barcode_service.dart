import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/code_generator.dart';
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
  /// Sinh ảnh QR Code dạng PNG nền trắng sắc nét kèm viền trắng chuẩn quét mã
  Future<Uint8List> generateQrPngBytes(String qrData, {double size = 600}) async {
    final painter = QrPainter(
      data: qrData,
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

    final int pixelSize = size.toInt();
    final double padding = size * 0.1;
    final double qrDrawSize = size - (padding * 2);

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, size));

    final bgPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size, size), bgPaint);

    canvas.save();
    canvas.translate(padding, padding);
    painter.paint(canvas, Size(qrDrawSize, qrDrawSize));
    canvas.restore();

    final picture = recorder.endRecording();
    final image = await picture.toImage(pixelSize, pixelSize);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Tạo file QR PNG trong bộ nhớ ứng dụng
  Future<File> saveQrPngToFile(String qrData, String fileBaseName) async {
    final bytes = await generateQrPngBytes(qrData);
    final dir = await getApplicationDocumentsDirectory();
    final qrDir = Directory(p.join(dir.path, 'qr_codes'));
    if (!await qrDir.exists()) {
      await qrDir.create(recursive: true);
    }
    final safeName = CodeGenerator.safeFileName(fileBaseName);
    final file = File(p.join(qrDir.path, '${safeName}_QR.png'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Tạo file Barcode Code 128 PNG nền trắng
  Future<File> saveBarcodePngToFile(String barcodeData, String fileBaseName) async {
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(280, 120, marginAll: 14),
        build: (ctx) => pw.Container(
          color: PdfColors.white,
          alignment: pw.Alignment.center,
          child: pw.BarcodeWidget(
            barcode: pw.Barcode.code128(),
            data: barcodeData,
            width: 240,
            height: 70,
            drawText: true,
          ),
        ),
      ),
    );
    final pdfBytes = await doc.save();
    final raster = await Printing.raster(pdfBytes, pages: [0], dpi: 220).first;
    final pngBytes = await raster.toPng();

    final dir = await getApplicationDocumentsDirectory();
    final bcDir = Directory(p.join(dir.path, 'barcodes'));
    if (!await bcDir.exists()) {
      await bcDir.create(recursive: true);
    }
    final safeName = CodeGenerator.safeFileName(fileBaseName);
    final file = File(p.join(bcDir.path, '${safeName}_BC.png'));
    await file.writeAsBytes(pngBytes, flush: true);
    return file;
  }

  static const MethodChannel _galleryChannel = MethodChannel('com.lst.orchid/gallery');

  Future<void> _putFileInAndroidGallery(File file) async {
    await _galleryChannel.invokeMethod('saveImageToGallery', {
      'filePath': file.path,
      'fileName': p.basename(file.path),
      'albumName': AppConstants.galleryAlbumName,
    });
  }

  /// Lưu trực tiếp ảnh QR PNG vào Thư viện ảnh (Gallery) trong album LST_Orchid_Manager
  Future<File> saveQrToGallery(String qrData, String fileBaseName) async {
    final file = await saveQrPngToFile(qrData, fileBaseName);
    await _putFileInAndroidGallery(file);
    return file;
  }

  /// Lưu trực tiếp ảnh Barcode PNG vào Thư viện ảnh (Gallery) trong album LST_Orchid_Manager
  Future<File> saveBarcodeToGallery(String barcodeData, String fileBaseName) async {
    final file = await saveBarcodePngToFile(barcodeData, fileBaseName);
    await _putFileInAndroidGallery(file);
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
                      data: orchid.qrCodeValue,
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
      name: 'Tem_${CodeGenerator.safeFileName(orchid.qrCodeValue)}.pdf',
      onLayout: (_) async => doc.save(),
    );
  }
}
