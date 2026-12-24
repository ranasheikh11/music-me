import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web/web.dart' as web;

import '../state/player_controller.dart';

JSObject? get _docPip {
  final v = (web.window as JSObject).getProperty<JSAny?>('documentPictureInPicture'.toJS);
  return v.isUndefinedOrNull ? null : v as JSObject;
}

/// Document Picture-in-Picture is Chrome/Edge desktop only.
bool get webPipSupported => _docPip != null;

const _css = '''
*{box-sizing:border-box;margin:0}
body{font-family:system-ui,sans-serif;background:linear-gradient(135deg,#e0f2fe,#bae6fd);color:#0b2540;height:100vh;display:flex;align-items:center;padding:10px 14px;gap:12px;overflow:hidden}
.art{width:64px;height:64px;border-radius:16px;flex:none;background:linear-gradient(135deg,#38bdf8,#0284c7)}
.info{flex:1;min-width:0}
.t{font-weight:800;font-size:14px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.a{font-size:12px;color:#52708a;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;margin-bottom:6px}
.wave{display:flex;gap:3px;align-items:center;height:16px}
.wave i{width:3px;border-radius:2px;background:#0284c7;height:14px;animation:w 1s ease-in-out infinite}
.wave i:nth-child(2n){animation-delay:.2s}.wave i:nth-child(3n){animation-delay:.45s}.wave i:nth-child(5n){animation-delay:.7s}
.paused .wave i{animation:none;height:4px}
@keyframes w{0%,100%{height:3px}50%{height:16px}}
button{border:0;background:none;font-size:20px;cursor:pointer;color:#075985;border-radius:50%;width:34px;height:34px}
button:hover{background:#ffffff88}
button.play{background:linear-gradient(135deg,#38bdf8,#0284c7);color:#fff;width:42px;height:42px}
''';

class WebPip {
  WebPip(this._ref) {
    _ref.listen(playerProvider, (_, s) {
      _syncMediaSession(s);
      _syncPip(s);
    });
    _initActions();
  }

  final Ref _ref;
  web.Window? _win;

  PlayerController get _c => _ref.read(playerProvider.notifier);

  // ── Media Session (media keys / lock screen) ──
  void _initActions() {
    final ms = web.window.navigator.mediaSession;
    void on(String a, void Function() f) => ms.setActionHandler(a, (() => f()).toJS);
    on('play', _c.togglePlay);
    on('pause', _c.togglePlay);
    on('nexttrack', _c.next);
    on('previoustrack', _c.previous);
  }

  String? _lastId;
  void _syncMediaSession(PlaybackState s) {
    final ms = web.window.navigator.mediaSession;
    final t = s.current;
    if (t == null) {
      ms.metadata = null;
      ms.playbackState = 'none';
      return;
    }
    if (t.id != _lastId) {
      _lastId = t.id;
      ms.metadata = web.MediaMetadata(web.MediaMetadataInit(
        title: t.title,
        artist: t.artist,
        album: t.album,
        artwork: [if (t.coverUrl != null) web.MediaImage(src: t.coverUrl!, sizes: '320x180')].toJS,
      ));
    }
    ms.playbackState = s.playing ? 'playing' : 'paused';
  }

  // ── Document Picture-in-Picture mini window ──
  Future<void> open() async {
    final pip = _docPip;
    if (pip == null) return;
    if (_win != null && !_win!.closed) return;
    final opts = {'width': 400, 'height': 96}.jsify();
    final win = await (pip.callMethod<JSPromise<web.Window>>('requestWindow'.toJS, opts)).toDart;
    _win = win;
    final doc = win.document;
    doc.head!.appendChild(web.HTMLStyleElement()..textContent = _css);
    doc.body!.innerHTML = '''
<div class="art" id="art"></div>
<div class="info"><div class="t" id="t"></div><div class="a" id="a"></div><div class="wave"><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></div></div>
<button id="prev">⏮</button><button class="play" id="play">▶</button><button id="next">⏭</button>
'''
        .toJS;
    void click(String id, void Function() f) => doc.getElementById(id)!.addEventListener('click', ((web.Event _) => f()).toJS);
    click('prev', _c.previous);
    click('play', _c.togglePlay);
    click('next', _c.next);
    _syncPip(_ref.read(playerProvider));
  }

  void _syncPip(PlaybackState s) {
    final win = _win;
    if (win == null || win.closed) return;
    final doc = win.document;
    final t = s.current;
    doc.getElementById('t')?.textContent = t?.title ?? 'Nothing playing';
    doc.getElementById('a')?.textContent = t?.artist ?? '';
    doc.getElementById('play')?.textContent = s.playing ? '⏸' : '▶';
    doc.body?.className = s.playing ? '' : 'paused';
    final art = doc.getElementById('art') as web.HTMLElement?;
    if (art != null && t?.coverUrl != null) {
      art.style.background = 'center/cover url("${t!.coverUrl}")';
    }
  }
}

final webPipProvider = Provider<WebPip>((ref) => WebPip(ref));
