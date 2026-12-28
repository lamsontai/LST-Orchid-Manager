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
  /// Sinh ảnh QR Code dạng PNG nền trắng sắc nét kèm thông tin Mã cây và Mã chậu bên dưới
  Future<Uint8List> generateQrPngBytes(
    String qrData, {
    String? maCay,
    String? maChau,
    double size = 600,
  }) async {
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

    final bool hasCaption = (maCay != null && maCay.isNotEmpty) || (maChau != null && maChau.isNotEmpty);
    final double padding = size * 0.08;
    final double qrDrawSize = size - (padding * 2);
    final double captionHeight = hasCaption ? 120.0 : 0.0;
    final double totalHeight = size + captionHeight;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size, totalHeight));

    // Nền trắng đặc
    final bgPaint = Paint()..color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(0, 0, size, totalHeight), bgPaint);

    // Vẽ mã QR
    canvas.save();
    canvas.translate(padding, padding);
    painter.paint(canvas, Size(qrDrawSize, qrDrawSize));
    canvas.restore();

    // Vẽ thông tin Mã cây và Mã chậu bên dưới mã QR
    if (hasCaption) {
      double currentY = size - (padding * 0.25);

      if (maCay != null && maCay.isNotEmpty) {
        final tp1 = TextPainter(
          text: TextSpan(
            text: 'Mã cây: $maCay',
            style: const TextStyle(
              color: Color(0xFF1B5E20),
              fontSize: 34,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: size - 32);
        tp1.paint(canvas, Offset((size - tp1.width) / 2, currentY));
        currentY += tp1.height + 8;
      }

      if (maChau != null && maChau.isNotEmpty) {
        final tp2 = TextPainter(
          text: TextSpan(
            text: 'Mã chậu: $maChau',
            style: const TextStyle(
              color: Color(0xFF1C2B1E),
              fontSize: 30,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: ui.TextDirection.ltr,
          textAlign: TextAlign.center,
        )..layout(maxWidth: size - 32);
        tp2.paint(canvas, Offset((size - tp2.width) / 2, currentY));
      }
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), totalHeight.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

  /// Tạo file QR PNG trong bộ nhớ ứng dụng (có kèm Mã cây & Mã chậu bên dưới)
  Future<File> saveQrPngToFile(Orchid orchid) async {
    final bytes = await generateQrPngBytes(
      orchid.qrCodeValue,
      maCay: orchid.maCay,
      maChau: orchid.maChau,
    );
    final dir = await getApplicationDocumentsDirectory();
    final qrDir = Directory(p.join(dir.path, 'qr_codes'));
    if (!await qrDir.exists()) {
      await qrDir.create(recursive: true);
    }
    final safeName = CodeGenerator.safeFileName('${orchid.maCay}_${orchid.maChau}');
    final file = File(p.join(qrDir.path, '${safeName}_QR.png'));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Tạo file Barcode Code 128 PNG nền trắng kèm Mã cây và Mã chậu bên dưới
  Future<File> saveBarcodePngToFile(Orchid orchid) async {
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
    doc.addPage(
      pw.Page(
        pageFormat: const PdfPageFormat(300, 155, marginAll: 14),
        build: (ctx) => pw.Container(
          color: PdfColors.white,
          alignment: pw.Alignment.center,
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: orchid.qrCodeValue,
                width: 260,
                height: 68,
                drawText: false,
              ),
              pw.SizedBox(height: 8),
              pw.Text(
                safeText('Mã cây: ${orchid.maCay}'),
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.green900,
                ),
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                safeText('Mã chậu: ${orchid.maChau}'),
                style: pw.TextStyle(
                  font: regularFont,
                  fontSize: 11,
                  color: PdfColors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final pdfBytes = await doc.save();
    final raster = await Printing.raster(pdfBytes, pages: [0], dpi: 240).first;
    final pngBytes = await raster.toPng();

    final dir = await getApplicationDocumentsDirectory();
    final bcDir = Directory(p.join(dir.path, 'barcodes'));
    if (!await bcDir.exists()) {
      await bcDir.create(recursive: true);
    }
    final safeName = CodeGenerator.safeFileName('${orchid.maCay}_${orchid.maChau}');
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
  Future<File> saveQrToGallery(Orchid orchid) async {
    final file = await saveQrPngToFile(orchid);
    await _putFileInAndroidGallery(file);
    return file;
  }

  /// Lưu trực tiếp ảnh Barcode PNG vào Thư viện ảnh (Gallery) trong album LST_Orchid_Manager
  Future<File> saveBarcodeToGallery(Orchid orchid) async {
    final file = await saveBarcodePngToFile(orchid);
    await _putFileInAndroidGallery(file);
    return file;
  }

  /// Tạo PDF tem nhãn chứa QR Code / Barcode và hiển thị rõ Mã cây + Mã chậu bên dưới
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
      final qrSide = (height * 0.56).clamp(38.0, 82.0);
      return pw.Container(
        width: width,
        height: height,
        padding: const pw.EdgeInsets.all(5),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColors.green900, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Row(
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
                        safeText(orchid.tenCay),
                        maxLines: 2,
                        overflow: pw.TextOverflow.clip,
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      if (includeBarcode) ...[
                        pw.SizedBox(height: 4),
                        pw.BarcodeWidget(
                          barcode: pw.Barcode.code128(),
                          data: orchid.qrCodeValue,
                          width: width * 0.52,
                          height: 18,
                          drawText: false,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Divider(height: 1, thickness: 0.4, color: PdfColors.grey400),
            pw.SizedBox(height: 3),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  safeText('Mã cây: ${orchid.maCay}'),
                  style: pw.TextStyle(
                    font: boldFont,
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.green900,
                  ),
                ),
                pw.Text(
                  safeText('Mã chậu: ${orchid.maChau}'),
                  style: pw.TextStyle(
                    font: regularFont,
                    fontSize: 8,
                    color: PdfColors.black,
                  ),
                ),
              ],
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
              buildLabelCard(82 * PdfPageFormat.mm, 48 * PdfPageFormat.mm),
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
