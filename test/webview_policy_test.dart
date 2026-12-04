import 'package:flutter_test/flutter_test.dart';
import 'package:kasirquh_v1/webview_policy.dart';

void main() {
  group('isInternalUrl', () {
    test('host V1 dianggap internal', () {
      expect(isInternalUrl(Uri.parse('https://kasirquh.vercel.app/')), isTrue);
      expect(
        isInternalUrl(Uri.parse('https://kasirquh.vercel.app/pelanggan/')),
        isTrue,
      );
      expect(
        isInternalUrl(Uri.parse('https://kasirquh.vercel.app/admin/')),
        isTrue,
      );
    });

    test('host lain bukan internal', () {
      expect(isInternalUrl(Uri.parse('https://wa.me/628123456789')), isFalse);
      expect(
        isInternalUrl(Uri.parse('https://api.qrserver.com/v1/create-qr-code/')),
        isFalse,
      );
    });

    test('skema non-http bukan internal', () {
      expect(isInternalUrl(Uri.parse('tel:+628123456789')), isFalse);
      expect(isInternalUrl(Uri.parse('mailto:warung@example.id')), isFalse);
    });
  });

  group('shouldOpenExternally', () {
    test('wa.me checkout dibuka di luar', () {
      expect(
        shouldOpenExternally(Uri.parse('https://wa.me/628123456789?text=Halo')),
        isTrue,
      );
    });

    test('URL V1 tetap di WebView', () {
      expect(
        shouldOpenExternally(Uri.parse('https://kasirquh.vercel.app/')),
        isFalse,
      );
    });

    test('tel: dan mailto: dibuka di luar', () {
      expect(shouldOpenExternally(Uri.parse('tel:+628123456789')), isTrue);
      expect(
        shouldOpenExternally(Uri.parse('mailto:warung@example.id')),
        isTrue,
      );
    });
  });

  group('fileNameFromUrl', () {
    test('ambil segmen terakhir path', () {
      expect(
        fileNameFromUrl(Uri.parse('https://kasirquh.vercel.app/laporan.csv')),
        'laporan.csv',
      );
    });

    test('path kosong memakai fallback', () {
      expect(
        fileNameFromUrl(
          Uri.parse('https://kasirquh.vercel.app/'),
          fallback: 'kasirquh.csv',
        ),
        'kasirquh.csv',
      );
    });

    test('karakter persen didekode', () {
      expect(
        fileNameFromUrl(
          Uri.parse('https://kasirquh.vercel.app/Data%20Transaksi.csv'),
        ),
        'Data Transaksi.csv',
      );
    });
  });
}
