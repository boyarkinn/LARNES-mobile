import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

// Optional desktop smoke test of the actual WebView assets. No camera, microphone,
// Jitsi service or server required. RTCStats and conference callbacks are synthetic.
const asset = file => fileURLToPath(new URL('../../assets/call/' + file, import.meta.url));
const platform = createRequire(new URL('../../../platform/package.json', import.meta.url));

test('bundled WebView prioritizes teacher video and repairs only the stalled player', async t => {
  let chromium;
  try { ({ chromium } = platform('playwright')); }
  catch (error) {
    if (error.code !== 'MODULE_NOT_FOUND') throw error;
    return t.skip('Requires the sibling platform Playwright installation');
  }
  const browser = await chromium.launch({
    channel: process.env.LESSON_BROWSER || (process.platform === 'win32' ? 'msedge' : undefined),
    args: ['--autoplay-policy=no-user-gesture-required'],
  });
  t.after(() => browser.close());
  const page = await browser.newPage({ viewport: { width: 1100, height: 800 } });
  const errors = [], batches = [];
  page.on('pageerror', e => errors.push(e.message));
  const origin = 'http://127.0.0.1:3218';
  await page.route('**/*', route => {
    const url = route.request().url();
    if (url === origin + '/stage') return route.fulfill({ path: asset('lesson_call_stage.html'), contentType: 'text/html' });
    if (url === origin + '/api/classroom/lesson-diagnostics') {
      batches.push(route.request().postDataJSON());
      return route.fulfill({ status: 202, body: '{}' });
    }
    return route.abort();
  });
  await page.goto(origin + '/stage');
  await page.addScriptTag({ path: asset('larnes-board.js') });
  const result = await page.evaluate(async () => {
    const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
    const lesson = crypto.randomUUID(), focus = crypto.randomUUID();
    const claims = { context: { user: { id: 'child:' + crypto.randomUUID() } },
      exp: Math.floor(Date.now() / 1000) + 1800, diagnostics: { version: 1, lessonSessionId: lesson } };
    boardInstalled = boardWorkspace = true;
    passHold = { mainRoom: lesson, room: crypto.randomUUID(), jwt: 'local.' + btoa(JSON.stringify(claims)) + '.test' };
    childRoomFocus = callRoomId = focus;
    updateCallDiagnostics(passHold);
    clearInterval(videoPathTimer); // Sample the same peer once before and once during the stall.
    videoPathTimer = null;
    callJoined = true;
    localEndpoint = 'localchild';
    teacherIds = ['teacher'];
    const tracks = {}, plans = [], sizes = [];
    let sample = 0;
    const pc = {
      peerconnection: { connectionState: 'connected' },
      async getStats() {
        sample += 100;
        return new Map(Object.entries(tracks).map(([id, t]) => [id, {
          id, type: 'inbound-rtp', kind: 'video', trackIdentifier: t.track.getTrack().id,
          packetsReceived: sample, framesDecoded: sample, packetsLost: 0, frameWidth: 640, frameHeight: 360,
        }]));
      },
    };
    room = { setReceiverConstraints: s => plans.push(s), getActivePeerConnection: () => pc,
      getForwardedSources: () => ['teacher-v0', 'peer-v0'] };
    for (const [id, left] of [['teacher', 0], ['peer', 520]]) {
      const el = document.createElement('video');
      el.style.cssText = 'position:fixed;z-index:200;left:' + left + 'px;top:15px;width:440px;height:420px';
      document.body.appendChild(el);
      const canvas = document.createElement('canvas');
      canvas.width = 640; canvas.height = 360;
      const ctx = canvas.getContext('2d'), stream = canvas.captureStream(24);
      let iteration = 0;
      setInterval(() => { ctx.fillStyle = iteration++ % 2 ? 'blue' : 'red'; ctx.fillRect(0, 0, 640, 360); }, 50);
      const track = { isMuted: () => false, isLocal: () => false, getTrack: () => stream.getVideoTracks()[0],
        getParticipantId: () => id, getSourceName: () => id + '-v0', getVideoType: () => 'camera',
        attaches: 0, attach(video) { this.attaches++; video.srcObject = stream; return video.play(); },
        detach(video) { video.srcObject = null; } };
      people[id] = { id, camera: track };
      tracks[id] = { track, el };
      bindBoardVideo(id, el);
    }
    const audio = new AudioContext(), oscillator = audio.createOscillator(), silence = audio.createGain();
    const dst = audio.createMediaStreamDestination();
    silence.gain.value = 0;
    oscillator.connect(silence).connect(dst);
    oscillator.start();
    await audio.resume();
    attachRemoteAudio({ isMuted: () => false, getParticipantId: () => 'teacher', getTrack: () => dst.stream.getAudioTracks()[0],
      attach(el) { el.srcObject = dst.stream; }, detach(el) { el.srcObject = null; } }, 'teacher');
    await delay(400);
    audioPlaybackProbe.tick();
    document.body.setAttribute('data-lesson-presentation', 'conversation');
    applyVideoReceive();
    const selected = plans.at(-1).selectedSources;
    const save = () => sizes.push(['teacher-v0', 'peer-v0'].map(name => plans.at(-1).constraints[name].maxHeight));
    save();
    for (const bandwidthKbps of [200, 200, 3000, 3000, 3000, 3000, 3000, 3000]) {
      videoReceiver.feedback(room, { connected: true, bandwidthKbps, lossPct: 0, received: 100 });
      save();
    }
    for (const visible of [false, true]) {
      lessonAppVisible = visible;
      mediaVisibilityChanged(); applyVideoReceive(); save();
    }
    for (const display of ['none', '']) {
      tracks.peer.el.style.display = display;
      await delay(200);
      applyVideoReceive(); save();
    }
    const states = () => remoteVideoViews.health().map(view => view.state);
    async function waitPlaying() {
      for (let i = 0; i < 40 && states().includes('waiting-frame'); i++) await delay(100);
      return states();
    }
    const before = await waitPlaying();
    observeVideoPath(); await delay(150);
    tracks.teacher.el.pause();
    await delay(6700);
    const stalled = states(), native = tracks.teacher.track.getTrack();
    const ignored = [remoteVideoViews.repairDecoded('teacher', native.id, 0, 'connected'),
      remoteVideoViews.repairDecoded('teacher', native.id, 10, 'disconnected')];
    observeVideoPath(); await delay(600);
    const recovered = states();
    clearRemoteAudio('teacher'); clearVideoBindings(); stopCallDiagnostics();
    return { selected, sizes, before, stalled, recovered, ignored, focus,
      attaches: [tracks.teacher.track.attaches, tracks.peer.track.attaches] };
  });
  await page.waitForTimeout(500);
  assert.deepEqual(result.selected, ['teacher-v0']);
  assert.deepEqual(result.sizes, [[720, 720], [720, 720], [360, 180], [360, 180], [360, 180], [720, 360],
    [720, 360], [720, 360], [720, 720], [0, 0], [720, 720], [720, 0], [720, 720]]);
  assert.deepEqual(result.before, ['playing', 'playing']);
  assert.deepEqual(result.stalled, ['stalled', 'playing']);
  assert.deepEqual(result.ignored, [false, false]);
  assert.deepEqual(result.recovered, ['playing', 'playing']);
  assert.deepEqual(result.attaches, [2, 1]);
  const events = batches.flatMap(batch => batch.events);
  const video = events.find(e => e.kind === 'video.path' && e.video.state === 'decoded-no-display')?.video;
  assert.ok(video && video.roomId === result.focus && video.repairs === 1 && video.frames === 100);
  assert.equal(video.mode, 'conversation');
  const audio = events.find(e => e.kind === 'audio.route' && e.audio.state === 'playing')?.audio;
  assert.equal(audio?.roomId, result.focus);
  assert.match(video.sourceRef, /^[0-9a-f]{16}$/);
  if (audio.sourceRef) assert.equal(audio.sourceRef, video.sourceRef);
  assert.ok(batches.every(b => b.runtime === 'webview'));
  assert.deepEqual(errors, []);
});
