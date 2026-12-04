// Kebijakan murni (tanpa Flutter) untuk shell WebView KasirQuh V1.
// Dipisah agar bisa diuji unit tanpa WebView sungguhan.

import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Host web V1 yang dibungkus. Semua navigasi di host ini tetap di WebView.
const String kV1Host = 'kasirquh.vercel.app';

/// URL awal aplikasi.
const String kV1HomeUrl = 'https://kasirquh.vercel.app/';

/// Benar bila error ini berasal dari frame utama.
///
/// flutter_inappwebview 6.1.5 TIDAK menyediakan `request.isForMainFrame`
/// (properti itu hanya ada di NavigationAction, bukan di URLRequest yang
/// dibawa onReceivedError), jadi pembedanya adalah URL: error frame utama
/// selalu membawa URL navigasi utama yang sedang berjalan, sedangkan
/// error subresource membawa URL berkasnya sendiri (mis. /_next/static/…).
/// Bila URL tidak diketahui, anggap frame utama agar kegagalan nyata
/// tidak pernah disembunyikan diam-diam.
bool isMainFrameError(Uri? requestUrl, Uri? mainFrameUrl) {
  if (requestUrl == null) return true;
  if (mainFrameUrl == null) return true;
  return requestUrl.toString() == mainFrameUrl.toString();
}

/// Benar bila error boleh dicoba ulang sekali secara otomatis: kegagalan
/// koneksi/jaringan sesaat (mis. net::ERR_CONNECTION_ABORTED sesudah idle
/// / Doze, atau timeout di 4G lambat). Error lain (URL salah, SSL, berkas
/// tidak ada) langsung tampil tanpa coba ulang.
bool isTransientWebError(WebResourceErrorType type, String description) {
  final transientTypes = <WebResourceErrorType>{
    WebResourceErrorType.CONNECTION_ABORTED,
    WebResourceErrorType.TIMEOUT,
    WebResourceErrorType.CANNOT_CONNECT_TO_HOST,
    WebResourceErrorType.HOST_LOOKUP,
    WebResourceErrorType.IO,
    WebResourceErrorType.NETWORK_CONNECTION_LOST,
    WebResourceErrorType.NOT_CONNECTED_TO_INTERNET,
    WebResourceErrorType.SERVER_UNREACHABLE,
    WebResourceErrorType.RESET,
  };
  if (transientTypes.contains(type)) return true;
  // Jaring pengaman bila pemetaan tipe Android tidak tepat: deskripsi
  // Chromium-nya sendiri (mis. "net::ERR_CONNECTION_ABORTED").
  final d = description.toUpperCase();
  return d.contains('ERR_CONNECTION_ABORTED') ||
      d.contains('ERR_TIMED_OUT') ||
      d.contains('ERR_NETWORK_CHANGED') ||
      d.contains('ERR_INTERNET_DISCONNECTED') ||
      d.contains('ERR_CONNECTION_RESET') ||
      d.contains('ERR_CONNECTION_CLOSED');
}

/// Benar bila error ini harus diabaikan sepenuhnya: muatan yang dibatalkan
/// (mis. navigasi baru menyusul sebelum muatan lama selesai) bukan
/// kegagalan — jangan tampilkan layar error, jangan coba ulang.
bool shouldIgnoreWebError(WebResourceErrorType type) =>
    type == WebResourceErrorType.CANCELLED;

/// Benar bila URL boleh dibuka di dalam WebView (host V1 atau relatif).
bool isInternalUrl(Uri url) {
  if (url.scheme != 'http' && url.scheme != 'https') return false;
  return url.host == kV1Host;
}

/// Benar bila URL harus dibuka di luar aplikasi (browser/WhatsApp/dll).
/// wa.me dipakai checkout V1; tel:/mailto: juga eksternal.
bool shouldOpenExternally(Uri url) {
  if (url.scheme == 'tel' || url.scheme == 'mailto') return true;
  if (url.scheme != 'http' && url.scheme != 'https') return true;
  return !isInternalUrl(url);
}

/// Nama berkas untuk unduhan (mis. CSV ekspor V1).
/// Ambil segmen terakhir path; bila kosong, pakai nama baku.
String fileNameFromUrl(Uri url, {String fallback = 'kasirquh-unduhan'}) {
  final last = url.pathSegments.isNotEmpty ? url.pathSegments.last : '';
  if (last.isEmpty) return fallback;
  return Uri.decodeComponent(last);
}
