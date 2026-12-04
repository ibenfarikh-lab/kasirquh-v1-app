import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'webview_policy.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KasirQuhV1App());
}

class KasirQuhV1App extends StatelessWidget {
  const KasirQuhV1App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KasirQuh V1',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2563EB)),
        useMaterial3: true,
      ),
      home: const WebViewScreen(),
    );
  }
}

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen>
    with WidgetsBindingObserver {
  static const _minimizeChannel = MethodChannel('kasirquh.v1/app');

  InAppWebViewController? _controller;
  PullToRefreshController? _refreshController;
  double _progress = 0;
  bool _hasError = false;
  String _errorMessage = '';

  // URL navigasi frame utama yang sedang berjalan. Dipakai membedakan
  // error frame utama vs subresource (plugin 6.1.5 tidak menyediakan
  // request.isForMainFrame di onReceivedError).
  Uri _mainFrameUrl = Uri.parse(kV1HomeUrl);

  // Benar bila halaman utama pernah termuat penuh sekali. Bila sudah
  // pernah termuat, error berikutnya hanya tampil sebagai banner —
  // halaman yang sudah ada tidak ditutup layar penuh.
  bool _hasLoadedOnce = false;

  // Hitung coba ulang otomatis untuk error sesaat pada satu navigasi.
  // Direset tiap onLoadStart; maksimal 1 kali.
  int _autoRetryCount = 0;

  // Naik tiap onLoadStart; dipakai menjaga coba ulang tertunda supaya
  // tidak menimpa navigasi baru yang sudah jalan.
  int _navigationGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshController = PullToRefreshController(
      settings: PullToRefreshSettings(color: const Color(0xFF2563EB)),
      onRefresh: () => _controller?.reload(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Sesudah idle (Doze / renderer dimatikan sistem), aplikasi kembali
  // dari background: bila sedang terjebak di layar error, muat ulang
  // otomatis tanpa menunggu ketukan Coba Lagi.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _hasError) {
      _controller?.reload();
    }
  }

  // window.print() di WebView Android tidak memunculkan dialog cetak
  // bawaan. Alihkan ke printCurrentPage() plugin lewat JS handler.
  static const _printOverrideJs = '''
(function() {
  if (window.__kqPrintPatched) return;
  window.__kqPrintPatched = true;
  window.print = function() {
    window.flutter_inappwebview.callHandler('kqPrint');
  };
})();
''';

  Future<void> _askPermissions(List<PermissionResourceType> resources) async {
    for (final resource in resources) {
      if (resource == PermissionResourceType.CAMERA ||
          resource == PermissionResourceType.CAMERA_AND_MICROPHONE) {
        await Permission.camera.request();
      }
      if (resource == PermissionResourceType.MICROPHONE ||
          resource == PermissionResourceType.CAMERA_AND_MICROPHONE) {
        await Permission.microphone.request();
      }
    }
  }

  Future<void> _handleDownload(Uri url) async {
    try {
      final response = await http.get(url);
      if (response.statusCode != 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unduhan gagal, coba lagi.')),
          );
        }
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/${fileNameFromUrl(url, fallback: 'kasirquh.csv')}',
      );
      await file.writeAsBytes(response.bodyBytes);
      // Bagikan berkas agar pengguna bisa menyimpan/membuka CSV-nya.
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)]),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unduhan gagal: $e')),
        );
      }
    }
  }

  Future<bool> _onBackPressed() async {
    final controller = _controller;
    if (controller != null && await controller.canGoBack()) {
      await controller.goBack();
      return false;
    }
    // Sudah di halaman awal: minimalkan aplikasi (bukan menutup paksa),
    // mengikuti perilaku back native V3 di tab.
    try {
      await _minimizeChannel.invokeMethod('minimize');
    } on MissingPluginException {
      // Di luar Android: biarkan sistem menangani.
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _onBackPressed();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(kV1HomeUrl)),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  domStorageEnabled: true,
                  databaseEnabled: true,
                  // TTS & bunyi notifikasi web boleh berbunyi tanpa gestur
                  // tambahan; pemicunya tetap dari interaksi pengguna di web.
                  mediaPlaybackRequiresUserGesture: false,
                  useHybridComposition: true,
                  cacheEnabled: true,
                  supportMultipleWindows: true,
                  javaScriptCanOpenWindowsAutomatically: true,
                ),
                pullToRefreshController: _refreshController,
                onWebViewCreated: (controller) {
                  _controller = controller;
                  controller.addJavaScriptHandler(
                    handlerName: 'kqPrint',
                    callback: (_) async {
                      await controller.printCurrentPage();
                    },
                  );
                },
                onLoadStart: (_, url) {
                  if (url != null) _mainFrameUrl = url;
                  _navigationGeneration++;
                  _autoRetryCount = 0;
                  setState(() {
                    _hasError = false;
                    _errorMessage = '';
                  });
                },
                onLoadStop: (controller, url) async {
                  if (url != null) _mainFrameUrl = url;
                  _hasLoadedOnce = true;
                  _refreshController?.endRefreshing();
                  await controller.evaluateJavascript(source: _printOverrideJs);
                },
                onProgressChanged: (_, progress) {
                  setState(() => _progress = progress / 100);
                },
                onReceivedError: (_, request, error) {
                  _refreshController?.endRefreshing();
                  // Muatan yang dibatalkan bukan kegagalan.
                  if (shouldIgnoreWebError(error.type)) return;
                  // Error subresource (JS/CSS/gambar) tidak boleh
                  // memicu layar error — halaman utama tetap jalan.
                  if (!isMainFrameError(request.url, _mainFrameUrl)) {
                    if (kDebugMode) {
                      debugPrint(
                        'Abaikan error subresource: ${request.url} '
                        '${error.description}',
                      );
                    }
                    return;
                  }
                  // Error sesaat pada frame utama: coba ulang sekali
                  // otomatis sesudah 1 detik, tanpa menampilkan error.
                  if (isTransientWebError(error.type, error.description) &&
                      _autoRetryCount < 1) {
                    _autoRetryCount++;
                    final generation = _navigationGeneration;
                    Future.delayed(const Duration(seconds: 1), () {
                      if (!mounted) return;
                      // Navigasi baru sudah jalan: jangan menimpanya.
                      if (_navigationGeneration != generation) return;
                      _controller?.reload();
                    });
                    return;
                  }
                  setState(() {
                    _hasError = true;
                    _errorMessage = error.description;
                  });
                },
                onPermissionRequest: (controller, request) async {
                  // Dipakai scan barcode (getUserMedia kamera) & input
                  // suara (mikrofon). Minta izin sistem dulu, lalu
                  // teruskan izin ke WebView hanya untuk yang diminta.
                  await _askPermissions(request.resources);
                  bool cameraRequested(PermissionResourceType r) =>
                      r == PermissionResourceType.CAMERA ||
                      r == PermissionResourceType.CAMERA_AND_MICROPHONE;
                  bool micRequested(PermissionResourceType r) =>
                      r == PermissionResourceType.MICROPHONE ||
                      r == PermissionResourceType.CAMERA_AND_MICROPHONE;
                  final wantsCamera =
                      request.resources.any(cameraRequested);
                  final wantsMic = request.resources.any(micRequested);
                  final cameraOk = !wantsCamera ||
                      await Permission.camera.isGranted;
                  final micOk =
                      !wantsMic || await Permission.microphone.isGranted;
                  final granted = <PermissionResourceType>[];
                  if (wantsCamera && cameraOk) {
                    granted.addAll(
                      request.resources.where(cameraRequested),
                    );
                  }
                  if (wantsMic && micOk) {
                    granted.addAll(request.resources.where(micRequested));
                  }
                  return PermissionResponse(
                    resources: granted,
                    action: granted.length == request.resources.length
                        ? PermissionResponseAction.GRANT
                        : PermissionResponseAction.DENY,
                  );
                },
                shouldOverrideUrlLoading: (controller, action) async {
                  final url = action.request.url;
                  if (url == null) {
                    return NavigationActionPolicy.ALLOW;
                  }
                  if (shouldOpenExternally(url)) {
                    // wa.me (checkout & bagikan), tel:, mailto:, dan
                    // tautan luar lainnya dibuka di aplikasi luar.
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
                onCreateWindow: (controller, action) async {
                  // window.open() web (mis. wa.me) dibuka di luar.
                  final url = action.request.url;
                  if (url != null) {
                    await launchUrl(url, mode: LaunchMode.externalApplication);
                  }
                  return false;
                },
                onDownloadStartRequest: (controller, request) async {
                  await _handleDownload(request.url);
                },
                onConsoleMessage: (controller, message) {
                  if (kDebugMode) {
                    debugPrint(
                      'WebView console [${message.messageLevel}]: '
                      '${message.message}',
                    );
                  }
                },
              ),
              if (_progress < 1 && !_hasError)
                LinearProgressIndicator(
                  value: _progress,
                  backgroundColor: Colors.transparent,
                  color: const Color(0xFF2563EB),
                ),
              // Belum pernah termuat: layar error penuh seperti dulu.
              if (_hasError && !_hasLoadedOnce)
                _ErrorView(
                  message: _errorMessage,
                  onRetry: () => _controller?.reload(),
                ),
              // Sudah pernah termuat: halaman tetap terlihat, error
              // hanya tampil sebagai banner di bawah dengan tombol
              // muat ulang — tidak menutup apa yang sudah ada.
              if (_hasError && _hasLoadedOnce)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _ErrorBanner(
                    message: _errorMessage,
                    onRetry: () => _controller?.reload(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(12),
      color: const Color(0xFFFFF3E0),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.wifi_off, color: Color(0xFFE65100)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message.isEmpty
                    ? 'Koneksi terputus, halaman terakhir tetap tampil.'
                    : message,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              child: const Text('Muat ulang'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 56, color: Color(0xFF2563EB)),
            const SizedBox(height: 16),
            const Text(
              'Tidak bisa membuka KasirQuh',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message.isEmpty
                  ? 'Periksa koneksi internet, lalu coba lagi.'
                  : message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: onRetry, child: const Text('Coba Lagi')),
            const SizedBox(height: 24),
            const Text(
              'KasirQuh V1 • v1.0.0+3',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
