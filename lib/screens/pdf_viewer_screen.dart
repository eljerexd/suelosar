import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';

import '../analytics/analytics_service.dart';
import '../app/instant_pop_material_page_route.dart';
import '../utils/app_motion.dart';
import '../widgets/app_notification.dart';
import '../widgets/responsive_desktop_shell.dart';

final Future<Set<String>> _bundledAssetPaths =
    AssetManifest.loadFromAssetBundle(rootBundle)
        .then((manifest) => manifest.listAssets().toSet());

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    required this.title,
    required this.assetPath,
    this.initialPage,
    this.lastPage,
    this.onPageChanged,
    super.key,
  });

  final String title;
  final String assetPath;

  /// 1-based physical PDF page to open on, and — whenever [lastPage] is
  /// also set — the lower bound of the page range the user is confined to.
  /// Optional and additive — Buenos Aires callers never pass this, so they
  /// keep opening at whatever page pdfrx defaults to (page 1), unchanged.
  /// Introduced for Santa Fe's single consolidated PDF, where a series
  /// lives at an arbitrary page range instead of being its own file (see
  /// SantaFeSeriesRepository).
  final int? initialPage;

  /// 1-based physical PDF page where the selected series ends. When both
  /// this and [initialPage] are set, the viewer clamps all navigation —
  /// swipe/scroll, keyboard, mouse wheel, and any programmatic `goTo*`
  /// call alike, since they all funnel through pdfrx's `normalizeMatrix`
  /// hook — to `[initialPage, lastPage]`, so the consolidated PDF's other
  /// series never become reachable and the series feels like its own
  /// independent document. If either is null, no range is enforced.
  final int? lastPage;

  /// Notified with the current 1-based page number whenever it changes
  /// (including the initial jump to [initialPage], once applied). Optional;
  /// existing callers are unaffected. This is also the hook a future phase
  /// would use to implement the [lastPage] boundary (clamp back via
  /// `PdfViewerController.goToPage` when the reported page exceeds it).
  final ValueChanged<int>? onPageChanged;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  static const double _minimumZoom = 0.25;
  static const double _maximumZoom = 5;
  static const double _zoomStep = 0.25;

  late final PdfViewerController _pdfController;
  final ValueNotifier<double> _zoomLevel = ValueNotifier<double>(1);
  final ValueNotifier<bool> _mobileScrollbarVisible = ValueNotifier<bool>(
    false,
  );
  bool _pdfOpenLogged = false;
  Timer? _mobileScrollbarHideTimer;

  // FASE 9 — prueba de hipótesis (Windows Release PDF en blanco): PdfViewer
  // .asset() no expone `maxSizeToCacheOnMemory`, así que los bytes del
  // asset se cargan acá y se sirven a través de PdfDocumentRefCustom, el
  // único punto de la API pública de pdfrx donde ese parámetro es
  // configurable. Ver PdfDocumentRefCustom más abajo para el porqué del
  // valor elegido.
  late final Future<Uint8List> _pdfBytesFuture = rootBundle
      .load(widget.assetPath)
      .then((data) => data.buffer.asUint8List());

  @override
  void initState() {
    super.initState();
    _pdfController = PdfViewerController()
      ..addListener(_handleControllerChanged);
  }

  @override
  void dispose() {
    _pdfController.removeListener(_handleControllerChanged);
    _mobileScrollbarHideTimer?.cancel();
    _zoomLevel.dispose();
    _mobileScrollbarVisible.dispose();
    super.dispose();
  }

  void _handleControllerChanged() {
    if (!_pdfController.isReady) return;
    final zoom = _pdfController.currentZoom;
    if (zoom.isFinite && (_zoomLevel.value - zoom).abs() >= 0.001) {
      _zoomLevel.value = zoom;
    }
    if (_usesAutoHideScrollbar) {
      _mobileScrollbarVisible.value = true;
      _mobileScrollbarHideTimer?.cancel();
      _mobileScrollbarHideTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) _mobileScrollbarVisible.value = false;
      });
    }
  }

  void _handleViewerReady() {
    _handleControllerChanged();
    // pdfrx asigna la página inicial directamente (sin notificarla), así que
    // onPageChanged nunca recibe la página en la que abre el documento.
    // Se informa aquí la página que el visor ya tiene como actual.
    final openedPage = _pdfController.pageNumber;
    if (openedPage != null) _handlePageChanged(openedPage);
    if (_pdfOpenLogged) return;
    _pdfOpenLogged = true;
    unawaited(AnalyticsService.instance.logPdfOpened());
  }

  void _handlePageChanged(int? pageNumber) {
    if (pageNumber != null) widget.onPageChanged?.call(pageNumber);
  }

  /// Whether [PdfViewerScreen.initialPage] and [PdfViewerScreen.lastPage]
  /// are both set, so navigation should be confined to that page range.
  /// Buenos Aires callers never set either, so this is always false there
  /// and the viewer behaves exactly as before.
  bool get _hasPageRange =>
      widget.initialPage != null && widget.lastPage != null;

  /// Restricts the viewer's pan/scroll matrix to the vertical span of pages
  /// `[initialPage, lastPage]`. Every matrix change — swipe/scroll, arrow
  /// keys, mouse wheel, and programmatic `goTo*` calls — is routed through
  /// pdfrx's `normalizeMatrix` hook before being applied
  /// (`PdfViewerController.value` setter / `_makeMatrixInSafeRange` in
  /// pdfrx 2.4.7), so this one function is enough to cover all of them; no
  /// per-gesture or per-button handling is needed.
  ///
  /// The horizontal axis is left clamped to the full document width
  /// (pdfrx's own default), since the consolidated PDF's pages share one
  /// horizontal layout and Santa Fe doesn't need to restrict panning there.
  ///
  /// Builds the result directly from [PdfMatrix4Ext]'s public `xZoomed`/
  /// `yZoomed`/`zoom` members — the same primitives pdfrx's own
  /// `_calcMatrixFor` composes a matrix from — rather than going through
  /// [PdfViewerController], so the clamp is pure and needs no attached,
  /// ready document to run (and so it stays correct even if this callback
  /// ever fires before the controller reports ready).
  Matrix4 _clampToPageRange(
    Matrix4 matrix,
    Size viewSize,
    PdfPageLayout layout,
    PdfViewerController? controller,
  ) {
    final pageLayouts = layout.pageLayouts;
    if (pageLayouts.isEmpty) return matrix;
    final minIndex = (widget.initialPage! - 1).clamp(0, pageLayouts.length - 1);
    final maxIndex = (widget.lastPage! - 1).clamp(0, pageLayouts.length - 1);
    final rangeTop = pageLayouts[minIndex].top;
    final rangeBottom = pageLayouts[maxIndex].bottom;

    final zoom = matrix.zoom;
    final position = matrix.calcPosition(viewSize);
    final hw = viewSize.width / 2 / zoom;
    final hh = viewSize.height / 2 / zoom;

    final x = _clampOrCenter(position.dx, hw, layout.documentSize.width - hw);
    final y = _clampOrCenter(position.dy, rangeTop + hh, rangeBottom - hh);
    if (x == position.dx && y == position.dy) return matrix;

    return matrix.clone()
      ..xZoomed = -x * zoom + viewSize.width / 2
      ..yZoomed = -y * zoom + viewSize.height / 2;
  }

  /// Clamps [value] to `[lower, upper]`. If the range is inverted (the
  /// content spans less than the viewport — e.g. a short series fully
  /// visible while zoomed out), centers within it instead, matching the
  /// fallback pdfrx's own default boundary clamp uses for an undersized
  /// document.
  static double _clampOrCenter(double value, double lower, double upper) {
    if (lower > upper) return (lower + upper) / 2;
    return value.clamp(lower, upper).toDouble();
  }

  bool get _usesAutoHideScrollbar =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _animateZoomTo(double requestedZoom) async {
    if (!_pdfController.isReady) return;
    final target = requestedZoom.clamp(_minimumZoom, _maximumZoom).toDouble();
    if ((target - _pdfController.currentZoom).abs() < 0.001) return;
    await _pdfController.setZoom(
      _pdfController.centerPosition,
      target,
      duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
    );
  }

  void _zoomIn() => unawaited(_animateZoomTo(_zoomLevel.value + _zoomStep));

  void _zoomOut() => unawaited(_animateZoomTo(_zoomLevel.value - _zoomStep));

  void _restoreInitialZoom() => unawaited(_fitRecommended());

  void _fitWidth() => unawaited(_fitCurrentPage(fitWidth: true));

  Future<void> _fitRecommended() async {
    if (!_pdfController.isReady || _pdfController.pages.isEmpty) return;
    final pageNumber = _pdfController.pageNumber ?? 1;
    final page = _pdfController.pages[pageNumber - 1];
    await _fitCurrentPage(fitWidth: page.width <= page.height);
  }

  Future<void> _fitCurrentPage({required bool fitWidth}) async {
    if (!_pdfController.isReady) return;
    final pageNumber = _pdfController.pageNumber ?? 1;
    final matrix = fitWidth
        ? _pdfController.calcMatrixFitWidthForPage(pageNumber: pageNumber)
        : _pdfController.calcMatrixForFit(pageNumber: pageNumber);
    await _pdfController.goTo(
      matrix,
      duration: AppMotion.duration(context, const Duration(milliseconds: 180)),
    );
  }

  Widget _buildScrollThumb(
    BuildContext context,
    Size thumbSize, {
    required bool desktop,
  }) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant
        .withValues(alpha: 0.62);
    final thumb = Center(
      child: SizedBox(
        width: 4,
        height: thumbSize.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
    if (desktop) return thumb;
    return ValueListenableBuilder<bool>(
      valueListenable: _mobileScrollbarVisible,
      builder: (context, visible, child) => AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: AppMotion.duration(
          context,
          const Duration(milliseconds: 160),
        ),
        child: child,
      ),
      child: thumb,
    );
  }

  Widget _buildViewer({required bool desktop}) {
    final showScrollThumb = desktop || _usesAutoHideScrollbar;
    return FutureBuilder<Uint8List>(
      future: _pdfBytesFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return const SizedBox.shrink();
        return PdfViewer(
          PdfDocumentRefCustom(
            fileSize: bytes.length,
            sourceName: widget.assetPath,
            // FASE 9 — prueba de hipótesis: forzar el umbral de "cachear en
            // memoria" muy por encima de cualquier PDF de SuelosAR (el más
            // grande hoy, el consolidado de Santa Fe, pesa ~3,2 MB), para que
            // pdfrx siempre use FPDF_LoadMemDocument y nunca la ruta "on
            // demand" (PdfiumFileAccessHelperWin32 en Windows).
            maxSizeToCacheOnMemory: 20 * 1024 * 1024,
            read: (buffer, position, size) {
              if (position + size > bytes.length) {
                size = bytes.length - position;
                if (size < 0) return -1;
              }
              for (var i = 0; i < size; i++) {
                buffer[i] = bytes[position + i];
              }
              return size;
            },
          ),
          controller: _pdfController,
          // Resolve the requested page during pdfrx's first layout. Applying
          // it from onViewerReady paints page 1 (the index) before jumping.
          initialPageNumber: widget.initialPage ?? 1,
          params: PdfViewerParams(
            backgroundColor: const Color(0xFFF5F5F5),
            underflowAnchor: PdfPageAnchor.center,
            sizeDelegateProvider: _SuelosArPdfSizeDelegateProvider(
              desktop: desktop,
              openingPageNumber: widget.initialPage ?? 1,
            ),
            onViewerReady: (_, _) => _handleViewerReady(),
            onPageChanged: _handlePageChanged,
            normalizeMatrix: _hasPageRange ? _clampToPageRange : null,
            behaviorControlParams: PdfViewerBehaviorControlParams(
              loadPageDimensionsOnDemand: _hasPageRange,
            ),
            viewerOverlayBuilder: showScrollThumb
                ? (context, _, _) => [
                    PdfViewerScrollThumb(
                      controller: _pdfController,
                      orientation: ScrollbarOrientation.right,
                      thumbSize: const Size(12, 64),
                      margin: 4,
                      thumbBuilder: (context, size, _, _) =>
                          _buildScrollThumb(context, size, desktop: desktop),
                    ),
                  ]
                : null,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = isSuelosArDesktopPlatform(context);
    final viewer = _buildViewer(desktop: desktop);
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: desktop
          ? CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.digit0, control: true):
                    _restoreInitialZoom,
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(
                    color: Color(0xFFF5F5F5),
                    child: SizedBox.expand(),
                  ),
                  viewer,
                  Positioned(
                    right: 20,
                    bottom: 20,
                    child: _DesktopPdfZoomControls(
                      zoomLevel: _zoomLevel,
                      onZoomOut: _zoomOut,
                      onZoomIn: _zoomIn,
                      onFitWidth: _fitWidth,
                    ),
                  ),
                ],
              ),
            )
          : viewer,
    );
  }
}

class _SuelosArPdfSizeDelegateProvider extends PdfViewerSizeDelegateProvider {
  const _SuelosArPdfSizeDelegateProvider({
    required this.desktop,
    required this.openingPageNumber,
  });

  final bool desktop;
  final int openingPageNumber;

  @override
  PdfViewerSizeDelegate create() => _SuelosArPdfSizeDelegate(
    desktop: desktop,
    openingPageNumber: openingPageNumber,
  );

  @override
  bool operator ==(Object other) =>
      other is _SuelosArPdfSizeDelegateProvider &&
      other.desktop == desktop &&
      other.openingPageNumber == openingPageNumber;

  @override
  int get hashCode => Object.hash(desktop, openingPageNumber);
}

class _SuelosArPdfSizeDelegate extends PdfViewerSizeDelegateSmart {
  _SuelosArPdfSizeDelegate({
    required this.desktop,
    required this.openingPageNumber,
  }) : super(
         minScale: desktop ? 0.25 : 0.01,
         maxScale: desktop ? 5 : 3,
         smartMaxScale: desktop ? 5 : 3,
         maxPagesVisible: 1,
         onePassRenderingScaleThreshold: 200 / 72,
       );

  final bool desktop;
  final int openingPageNumber;
  PdfViewerController? _controller;

  static const double _desktopMinimumZoom = 0.25;
  static const double _desktopMaximumZoom = 5;
  static const double _mobileMaximumZoom = 3;
  static const double _desktopInitialScaleFactor = 0.9;

  @override
  void init(PdfViewerController controller) {
    super.init(controller);
    _controller = controller;
  }

  @override
  void dispose() {
    _controller = null;
    super.dispose();
  }

  @override
  PdfViewerLayoutMetrics calculateMetrics({
    required Size viewSize,
    required PdfPageLayout? layout,
    required int? pageNumber,
    required double pageMargin,
    required EdgeInsets? boundaryMargin,
  }) {
    final base = super.calculateMetrics(
      viewSize: viewSize,
      layout: layout,
      pageNumber: pageNumber,
      pageMargin: pageMargin,
      boundaryMargin: boundaryMargin,
    );
    if (desktop || layout == null || layout.pageLayouts.isEmpty) {
      return PdfViewerLayoutMetrics(
        minScale: desktop ? _desktopMinimumZoom : base.minScale,
        maxScale: desktop ? _desktopMaximumZoom : _mobileMaximumZoom,
        coverScale: base.coverScale,
        alternativeFitScale: base.alternativeFitScale,
      );
    }

    final page =
        layout.pageLayouts[(openingPageNumber - 1).clamp(
          0,
          layout.pageLayouts.length - 1,
        )];
    final openingScale = _openingScale(
      viewSize: viewSize,
      page: page,
      pageMargin: pageMargin,
      boundaryMargin: boundaryMargin,
    ).clamp(0.01, _mobileMaximumZoom).toDouble();
    return PdfViewerLayoutMetrics(
      minScale: openingScale,
      maxScale: _mobileMaximumZoom,
      coverScale: base.coverScale,
      alternativeFitScale: base.alternativeFitScale,
    );
  }

  @override
  void onLayoutInitialized({
    required PdfViewerLayoutSnapshot state,
    required int initialPageNumber,
    required double coverScale,
    required double? alternativeFitScale,
    required PdfPageLayout layout,
    required PdfDocument document,
  }) {
    final controller = _controller;
    if (controller == null || document.pages.isEmpty) return;
    final pageIndex = (initialPageNumber - 1).clamp(
      0,
      document.pages.length - 1,
    );
    final page = document.pages[pageIndex];
    final fittedScale = page.width > page.height
        ? alternativeFitScale ?? coverScale
        : coverScale;
    final initialScale = desktop
        ? (fittedScale * _desktopInitialScaleFactor).clamp(
            _desktopMinimumZoom,
            _desktopMaximumZoom,
          )
        : fittedScale.clamp(state.minScale, _mobileMaximumZoom);
    unawaited(
      controller.setZoom(
        Offset.zero,
        initialScale.toDouble(),
        duration: Duration.zero,
      ),
    );
  }

  static double _openingScale({
    required Size viewSize,
    required Rect page,
    required double pageMargin,
    required EdgeInsets? boundaryMargin,
  }) {
    final horizontalBoundary =
        boundaryMargin == null || boundaryMargin.horizontal.isInfinite
        ? 0.0
        : boundaryMargin.horizontal;
    final verticalBoundary =
        boundaryMargin == null || boundaryMargin.vertical.isInfinite
        ? 0.0
        : boundaryMargin.vertical;
    final horizontalScale =
        viewSize.width / (page.width + horizontalBoundary + pageMargin * 2);
    if (page.width <= page.height) return horizontalScale;
    final verticalScale =
        viewSize.height / (page.height + verticalBoundary + pageMargin * 2);
    return math.min(horizontalScale, verticalScale);
  }
}

class _DesktopPdfZoomControls extends StatelessWidget {
  const _DesktopPdfZoomControls({
    required this.zoomLevel,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onFitWidth,
  });

  final ValueListenable<double> zoomLevel;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;
  final VoidCallback onFitWidth;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.surface,
      elevation: 5,
      shadowColor: colorScheme.shadow.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 200,
        child: Row(
          children: [
            IconButton(
              tooltip: 'Alejar',
              onPressed: onZoomOut,
              icon: const Icon(Icons.remove),
            ),
            Expanded(
              child: ValueListenableBuilder<double>(
                valueListenable: zoomLevel,
                builder: (context, value, _) => Text(
                  '${(value * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Acercar',
              onPressed: onZoomIn,
              icon: const Icon(Icons.add),
            ),
            SizedBox(
              height: 24,
              child: VerticalDivider(
                width: 1,
                color: colorScheme.outlineVariant,
              ),
            ),
            IconButton(
              tooltip: 'Ajustar al ancho',
              onPressed: onFitWidth,
              icon: const Icon(Icons.fit_screen),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks the user which document to open when a series has several PDFs in
/// the bundle. The app does not decide which one is canonical, so every
/// option is shown with its file name. Returns null if the user cancels.
Future<String?> chooseSeriesPdf(
  BuildContext context, {
  required String seriesName,
  required List<String> assetPaths,
}) {
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Documentos de $seriesName'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hay más de un documento para esta serie. La aplicación no '
              'determina cuál es el canónico; podés abrir cualquiera de los dos.',
            ),
            const SizedBox(height: 8),
            for (final assetPath in assetPaths)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(assetPath.split('/').last),
                onTap: () => Navigator.of(dialogContext).pop(assetPath),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    ),
  );
}

Future<bool> openLocalPdfViewer(
  BuildContext context, {
  required String title,
  required String assetPath,
  required String unavailableMessage,
  int? initialPage,
  int? lastPage,
}) async {
  if (isSuelosArCompactAndroidPortrait(context)) {
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.hide'));
  }
  final availableAssets = await _bundledAssetPaths;
  if (!availableAssets.contains(assetPath)) {
    if (context.mounted) {
      AppNotification.show(
        context,
        message: unavailableMessage,
        type: AppNotificationType.error,
      );
    }
    return false;
  }

  if (!context.mounted) return false;
  await Navigator.of(context).push(
    InstantPopMaterialPageRoute<void>(
      builder: (_) => PdfViewerScreen(
        title: title,
        assetPath: assetPath,
        initialPage: initialPage,
        lastPage: lastPage,
      ),
    ),
  );
  return true;
}
