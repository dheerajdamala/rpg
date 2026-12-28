import 'dart:async';
import 'dart:convert' show jsonEncode, utf8;
import 'dart:io' show HttpServer, HttpStatus, InternetAddress;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:webview_flutter/webview_flutter.dart';

/// All toggleable gear meshes present across our 4 CC0 KayKit Hero GLBs.
const List<String> kAllToggleableGearNodes = [
  // Knight
  '1H_Sword',
  '2H_Sword',
  '1H_Sword_Offhand',
  'Badge_Shield',
  'Rectangle_Shield',
  'Round_Shield',
  'Spike_Shield',
  'Knight_Helmet',
  'Knight_Cape',
  // Barbarian
  '1H_Axe',
  '2H_Axe',
  '1H_Axe_Offhand',
  'Barbarian_Round_Shield',
  'Mug',
  'Barbarian_Hat',
  'Barbarian_Cape',
  // Mage
  '1H_Wand',
  '2H_Staff',
  'Spellbook',
  'Spellbook_open',
  'Mage_Hat',
  'Mage_Cape',
  // Rogue
  'Knife',
  'Knife_Offhand',
  '1H_Crossbow',
  '2H_Crossbow',
  'Throwable',
  'Rogue_Cape',
];

String heroClassToModelFile(String rpgClass) {
  switch (rpgClass.toLowerCase()) {
    case 'barbarian':
      return 'Barbarian.glb';
    case 'mage':
      return 'Mage.glb';
    case 'rogue':
      return 'Rogue_Hooded.glb';
    case 'knight':
    default:
      return 'Knight.glb';
  }
}

/// Interactive 3D Hero viewer powered by local bundled `<model-viewer>` over
/// a loopback HTTP proxy. Supports live Hero Class swaps, real-time 3D gear
/// mesh equipping, armor tinting, and 76 KayKit RPG animations.
class Hero3DViewer extends StatefulWidget {
  final String heroClass;
  final Set<String> activeGearNodes;
  final Color? armorTint;
  final String animationName;
  final bool isPlaying;
  final bool autoRotate;
  final String cameraOrbit;
  final String cameraTarget;
  final int cameraNonce;

  const Hero3DViewer({
    super.key,
    required this.heroClass,
    required this.activeGearNodes,
    this.armorTint,
    this.animationName = 'Idle',
    this.isPlaying = true,
    this.autoRotate = true,
    this.cameraOrbit = '18deg 78deg 3.6m',
    this.cameraTarget = '0m 1.0m 0m',
    this.cameraNonce = 0,
  });

  @override
  State<Hero3DViewer> createState() => _Hero3DViewerState();
}

class _Hero3DViewerState extends State<Hero3DViewer> {
  HttpServer? _proxy;
  WebViewController? _controller;
  String? _proxyUrl;
  bool _modelLoaded = false;
  String _loadedModelFile = '';

  @override
  void initState() {
    super.initState();
    _loadedModelFile = heroClassToModelFile(widget.heroClass);
    unawaited(_startProxyAndWebView());
  }

  @override
  void didUpdateWidget(covariant Hero3DViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextModel = heroClassToModelFile(widget.heroClass);
    if (nextModel != _loadedModelFile) {
      _loadedModelFile = nextModel;
      _modelLoaded = false;
      _runJs('window.setHeroModel(${jsonEncode("/model/$nextModel")});');
      return;
    }
    if (!setEquals(oldWidget.activeGearNodes, widget.activeGearNodes)) {
      _applyGearVisibility();
    }
    if (oldWidget.armorTint != widget.armorTint) {
      _applyTint();
    }
    if (oldWidget.animationName != widget.animationName ||
        oldWidget.isPlaying != widget.isPlaying) {
      _applyAnimation();
    }
    if (oldWidget.autoRotate != widget.autoRotate) {
      _applyAutoRotate();
    }
    if (oldWidget.cameraNonce != widget.cameraNonce) {
      _applyCamera();
    }
  }

  @override
  void dispose() {
    unawaited(_proxy?.close(force: true));
    super.dispose();
  }

  Future<void> _startProxyAndWebView() async {
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _proxy = server;
      final url = 'http://127.0.0.1:${server.port}/';
      _proxyUrl = url;

      server.listen((req) async {
        final res = req.response;
        try {
          final path = req.uri.path;
          if (path == '/' || path == '/index.html') {
            final bytes = utf8.encode(_buildHtml(_loadedModelFile));
            res
              ..statusCode = HttpStatus.ok
              ..headers.add('Content-Type', 'text/html;charset=UTF-8')
              ..headers.add('Content-Length', bytes.length.toString())
              ..add(bytes);
          } else if (path == '/model-viewer.min.js') {
            final data = await _readAsset(
                'packages/flutter_3d_controller/assets/model-viewer.min.js');
            res
              ..statusCode = HttpStatus.ok
              ..headers
                  .add('Content-Type', 'application/javascript;charset=UTF-8')
              ..headers.add('Content-Length', data.lengthInBytes.toString())
              ..add(data);
          } else if (path.startsWith('/model/') && path.endsWith('.glb')) {
            final fileName = path.substring('/model/'.length);
            final data = await _readAsset('assets/models/$fileName');
            res
              ..statusCode = HttpStatus.ok
              ..headers.add('Content-Type', 'model/gltf-binary')
              ..headers.add('Access-Control-Allow-Origin', '*')
              ..headers.add('Content-Length', data.lengthInBytes.toString())
              ..add(data);
          } else {
            res.statusCode = HttpStatus.notFound;
          }
        } catch (e) {
          debugPrint('Hero3D proxy error: $e');
          res.statusCode = HttpStatus.internalServerError;
        } finally {
          await res.close();
        }
      });

      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.transparent)
        ..addJavaScriptChannel(
          'HeroBridge',
          onMessageReceived: (msg) {
            if (msg.message == 'loaded') {
              _modelLoaded = true;
              _applyGearVisibility();
              _applyTint();
              _applyAnimation();
              _applyAutoRotate();
            }
          },
        );

      await ctrl.loadRequest(Uri.parse(url));
      if (!mounted) return;
      setState(() => _controller = ctrl);
    } catch (e) {
      debugPrint('Hero3D init error: $e');
    }
  }

  Future<Uint8List> _readAsset(String key) async {
    final bd = await rootBundle.load(key);
    return bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
  }

  void _runJs(String js) {
    final c = _controller;
    if (c == null) return;
    unawaited(c.runJavaScript(js).catchError((Object e) {
      debugPrint('Hero3D JS error: $e');
    }));
  }

  void _applyGearVisibility() {
    if (!_modelLoaded) return;
    final all = jsonEncode(kAllToggleableGearNodes);
    final active = jsonEncode(widget.activeGearNodes.toList());
    _runJs('window.applyGear($all, $active);');
  }

  void _applyTint() {
    if (!_modelLoaded) return;
    final c = widget.armorTint;
    if (c == null) {
      _runJs('window.applyTint(1, 1, 1);');
    } else {
      // Blend subtly with white so original hand-painted KayKit details shine through
      final r = 0.55 + (c.r * 0.45);
      final g = 0.55 + (c.g * 0.45);
      final b = 0.55 + (c.b * 0.45);
      _runJs(
          'window.applyTint(${r.toStringAsFixed(3)}, ${g.toStringAsFixed(3)}, ${b.toStringAsFixed(3)});');
    }
  }

  void _applyAnimation() {
    if (!_modelLoaded) return;
    _runJs(
        'window.setAnim(${jsonEncode(widget.animationName)}, ${widget.isPlaying});');
  }

  void _applyAutoRotate() {
    _runJs('window.setAutoRotate(${widget.autoRotate});');
  }

  void _applyCamera() {
    _runJs(
        'window.setCamera(${jsonEncode(widget.cameraOrbit)}, ${jsonEncode(widget.cameraTarget)});');
  }

  String _buildHtml(String modelFile) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <script type="module" src="/model-viewer.min.js"></script>
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; overflow: hidden; background: transparent; }
    model-viewer {
      width: 100%;
      height: 100%;
      background-color: transparent;
      --poster-color: transparent;
      --progress-bar-color: #D4AF37;
      --progress-bar-height: 2px;
    }
  </style>
</head>
<body>
  <model-viewer
    id="mv"
    src="/model/$modelFile"
    camera-controls
    touch-action="pan-y"
    interaction-prompt="none"
    shadow-intensity="0.85"
    shadow-softness="0.85"
    exposure="1.08"
    camera-orbit="${widget.cameraOrbit}"
    camera-target="${widget.cameraTarget}"
    min-camera-orbit="auto 30deg 1.4m"
    max-camera-orbit="auto 105deg 6.5m"
    animation-name="${widget.animationName}"
    autoplay
    auto-rotate
    rotation-per-second="14deg">
  </model-viewer>
  <script>
    const mv = document.getElementById('mv');

    function getScene() {
      const syms = Object.getOwnPropertySymbols(mv);
      const s = syms.find(x => x.description === 'scene');
      return s ? mv[s] : null;
    }

    function requestRender() {
      const syms = Object.getOwnPropertySymbols(mv);
      const r = syms.find(x => x.description === 'needsRender');
      if (r && typeof mv[r] === 'function') {
        try { mv[r](); } catch (_) {}
      }
    }

    window.applyGear = function(allParts, activeParts) {
      const scene = getScene();
      if (!scene) return;
      const allSet = new Set(allParts);
      const activeSet = new Set(activeParts);
      scene.traverse(obj => {
        if (allSet.has(obj.name)) {
          obj.visible = activeSet.has(obj.name);
        }
      });
      requestRender();
    };

    window.applyTint = function(r, g, b) {
      try {
        const mats = mv.model && mv.model.materials ? mv.model.materials : [];
        for (const m of mats) {
          if (m.pbrMetallicRoughness && m.pbrMetallicRoughness.setBaseColorFactor) {
            m.pbrMetallicRoughness.setBaseColorFactor([r, g, b, 1]);
          }
        }
      } catch (_) {}
    };

    window.setAnim = function(name, playing) {
      try {
        const avail = mv.availableAnimations || [];
        if (avail.includes(name)) {
          mv.animationName = name;
        } else if (avail.length > 0 && !mv.animationName) {
          mv.animationName = avail[0];
        }
        if (playing) {
          mv.play();
        } else {
          mv.pause();
        }
      } catch (_) {}
    };

    window.setAutoRotate = function(enabled) {
      if (enabled) mv.setAttribute('auto-rotate', '');
      else mv.removeAttribute('auto-rotate');
    };

    window.setCamera = function(orbit, target) {
      mv.cameraOrbit = orbit;
      mv.cameraTarget = target;
    };

    window.setHeroModel = function(src) {
      mv.src = src;
    };

    mv.addEventListener('load', () => {
      if (window.HeroBridge) HeroBridge.postMessage('loaded');
    });
  </script>
</body>
</html>
''';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null || _proxyUrl == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Color(0xFFD4AF37),
          strokeWidth: 2,
        ),
      );
    }
    return WebViewWidget(
      controller: ctrl,
      gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
      },
    );
  }
}
