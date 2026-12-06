import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simo_learn/data/share/file_share.dart';
import 'package:simo_learn/features/premium/image_pdf.dart';
import 'package:simo_learn/presentation/widgets/re_toast.dart';

/// The sample weekly report shown on the premium page and the locked report.
const sampleReportAsset = 'assets/images/premium/report_sample.jpg';

/// Its size in pixels, for the PDF page.
const _sampleWidth = 1112, _sampleHeight = 1572;

/// The button: a download on the web, the share sheet (which saves it too)
/// on a phone.
const sampleReportLabel = 'دریافت نمونهٔ PDF';

/// The sample as the one-page A4 PDF a premium student gets each week: on
/// the web a download, on Android the share sheet.
Future<void> shareSampleReport(BuildContext context) async {
  try {
    final jpeg = (await rootBundle.load(sampleReportAsset)).buffer.asUint8List();
    final pdf = imagePdf(jpeg, pixelWidth: _sampleWidth, pixelHeight: _sampleHeight);
    final shared = await shareFile(pdf, name: 'saimo-report-sample.pdf', mime: 'application/pdf', title: 'نمونهٔ گزارش هفتگی سایمو');
    if (!shared && context.mounted) {
      showReToast(context, 'دریافت فایل روی این دستگاه ممکن نیست.', ReToastType.error);
    }
  } catch (_) {
    if (context.mounted) showReToast(context, 'دریافت نمونهٔ PDF ناموفق بود. لطفاً دوباره امتحان کنید.', ReToastType.error);
  }
}
