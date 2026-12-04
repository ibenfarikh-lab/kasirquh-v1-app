// Kebijakan murni (tanpa Flutter) untuk shell WebView KasirQuh V1.
// Dipisah agar bisa diuji unit tanpa WebView sungguhan.

/// Host web V1 yang dibungkus. Semua navigasi di host ini tetap di WebView.
const String kV1Host = 'kasirquh.vercel.app';

/// URL awal aplikasi.
const String kV1HomeUrl = 'https://kasirquh.vercel.app/';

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
