import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../app/app_theme.dart';
import '../../app/strings.dart';
import '../../services/image_storage_service.dart';

class PdfAttachmentViewer extends StatefulWidget {
  const PdfAttachmentViewer({
    super.key,
    required this.path,
    required this.title,
  });

  final String path;
  final String title;

  @override
  State<PdfAttachmentViewer> createState() => _PdfAttachmentViewerState();
}

class _PdfAttachmentViewerState extends State<PdfAttachmentViewer> {
  final _controller = PdfViewerController();
  Timer? _pageUpdateTimer;
  bool _checkingFile = true;
  bool _loadingDocument = true;
  bool _loadFailed = false;
  int _reloadKey = 0;
  String? _readablePath;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_scheduleToolbarRefresh);
    _checkFile();
  }

  @override
  void dispose() {
    _pageUpdateTimer?.cancel();
    _controller.removeListener(_scheduleToolbarRefresh);
    super.dispose();
  }

  Future<void> _checkFile() async {
    String? readablePath;
    try {
      readablePath = await ImageStorageService().readablePath(widget.path);
    } on Object {
      readablePath = null;
    }
    final exists = readablePath != null && await File(readablePath).exists();
    if (!mounted) return;
    setState(() {
      _readablePath = exists ? readablePath : null;
      _checkingFile = false;
      _loadFailed = !exists;
      _loadingDocument = exists;
    });
  }

  void _onDocumentLoadFinished(PdfDocumentRef document, bool succeeded) {
    if (!mounted) return;
    setState(() {
      _loadingDocument = false;
      _loadFailed = !succeeded;
    });
  }

  void _scheduleToolbarRefresh() {
    if (_pageUpdateTimer?.isActive ?? false) return;
    _pageUpdateTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() {});
    });
  }

  void _retry() {
    setState(() {
      _checkingFile = true;
      _loadingDocument = true;
      _loadFailed = false;
      _reloadKey++;
    });
    _checkFile();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: _checkingFile
          ? Center(
              child: Semantics(
                label: tr(context, 'pdfLoading'),
                child: const CircularProgressIndicator(),
              ),
            )
          : _loadFailed
          ? _errorState(context)
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      PdfViewer.file(
                        _readablePath!,
                        key: ValueKey(_reloadKey),
                        controller: _controller,
                        params: PdfViewerParams(
                          backgroundColor: AppTheme.background,
                          onDocumentLoadFinished: _onDocumentLoadFinished,
                        ),
                      ),
                      if (_loadingDocument)
                        const Align(
                          alignment: Alignment.topCenter,
                          child: LinearProgressIndicator(),
                        ),
                    ],
                  ),
                ),
                _viewerControls(context),
              ],
            ),
    );
  }

  Widget _viewerControls(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                tooltip: tr(context, 'pdfPreviousPage'),
                onPressed:
                    !_controller.isReady || (_controller.pageNumber ?? 1) <= 1
                    ? null
                    : () => _controller.goToPage(
                        pageNumber: (_controller.pageNumber ?? 1) - 1,
                      ),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                _controller.isReady
                    ? '${_controller.pageNumber ?? 1} / ${_controller.pageCount}'
                    : tr(context, 'pdfPageLoading'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              IconButton(
                tooltip: tr(context, 'pdfNextPage'),
                onPressed:
                    !_controller.isReady ||
                        (_controller.pageNumber ?? 1) >= _controller.pageCount
                    ? null
                    : () => _controller.goToPage(
                        pageNumber: (_controller.pageNumber ?? 1) + 1,
                      ),
                icon: const Icon(Icons.chevron_right),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: tr(context, 'pdfZoomOut'),
                onPressed: !_controller.isReady
                    ? null
                    : () => _controller.zoomDown(),
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                tooltip: tr(context, 'pdfZoomIn'),
                onPressed: !_controller.isReady
                    ? null
                    : () => _controller.zoomUp(),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorState(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.picture_as_pdf_outlined,
            size: 44,
            color: AppTheme.muted,
          ),
          const SizedBox(height: 12),
          Text(tr(context, 'pdfOpenError'), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _retry,
            icon: const Icon(Icons.refresh),
            label: Text(tr(context, 'retry')),
          ),
        ],
      ),
    ),
  );
}
