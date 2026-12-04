import 'package:flutter_inappwebview/flutter_inappwebview.dart';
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

  group('isMainFrameError', () {
    test('URL sama dengan navigasi utama = frame utama', () {
      expect(
        isMainFrameError(
          Uri.parse('https://kasirquh.vercel.app/pelanggan/'),
          Uri.parse('https://kasirquh.vercel.app/pelanggan/'),
        ),
        isTrue,
      );
    });

    test('URL subresource (JS/CSS) bukan frame utama', () {
      expect(
        isMainFrameError(
          Uri.parse('https://kasirquh.vercel.app/_next/static/chunk.js'),
          Uri.parse('https://kasirquh.vercel.app/pelanggan/'),
        ),
        isFalse,
      );
      expect(
        isMainFrameError(
          Uri.parse('https://kasirquh.vercel.app/assets/gambar.png'),
          Uri.parse('https://kasirquh.vercel.app/'),
        ),
        isFalse,
      );
    });

    test('URL tidak diketahui = anggap frame utama (fail safe)', () {
      expect(isMainFrameError(null, Uri.parse('https://kasirquh.vercel.app/')), isTrue);
      expect(isMainFrameError(Uri.parse('https://kasirquh.vercel.app/'), null), isTrue);
    });
  });

  group('isTransientWebError', () {
    test('CONNECTION_ABORTED sesudah idle = sesaat', () {
      expect(
        isTransientWebError(
          WebResourceErrorType.CONNECTION_ABORTED,
          'net::ERR_CONNECTION_ABORTED',
        ),
        isTrue,
      );
      expect(
        isTransientWebError(WebResourceErrorType.TIMEOUT, 'net::ERR_TIMED_OUT'),
        isTrue,
      );
      expect(
        isTransientWebError(
          WebResourceErrorType.NETWORK_CONNECTION_LOST,
          'net::ERR_NETWORK_CHANGED',
        ),
        isTrue,
      );
    });

    test('deskripsi Chromium menolong bila tipe tidak tepat', () {
      expect(
        isTransientWebError(
          WebResourceErrorType.UNKNOWN,
          'net::ERR_CONNECTION_ABORTED',
        ),
        isTrue,
      );
      expect(
        isTransientWebError(
          WebResourceErrorType.UNKNOWN,
          'net::ERR_INTERNET_DISCONNECTED',
        ),
        isTrue,
      );
    });

    test('error permanen bukan sesaat', () {
      expect(
        isTransientWebError(WebResourceErrorType.BAD_URL, 'net::ERR_INVALID_URL'),
        isFalse,
      );
      expect(
        isTransientWebError(
          WebResourceErrorType.FAILED_SSL_HANDSHAKE,
          'net::ERR_CERT_AUTHORITY_INVALID',
        ),
        isFalse,
      );
      expect(
        isTransientWebError(
          WebResourceErrorType.FILE_NOT_FOUND,
          'net::ERR_FILE_NOT_FOUND',
        ),
        isFalse,
      );
    });
  });

  group('shouldIgnoreWebError', () {
    test('CANCELLED diabaikan, TIMEOUT tidak', () {
      expect(shouldIgnoreWebError(WebResourceErrorType.CANCELLED), isTrue);
      expect(shouldIgnoreWebError(WebResourceErrorType.TIMEOUT), isFalse);
      expect(
        shouldIgnoreWebError(WebResourceErrorType.CONNECTION_ABORTED),
        isFalse,
      );
    });
  });
}
