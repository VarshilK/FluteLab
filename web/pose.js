// Body tracking for Angle Check. Video is analysed here, in the browser, and is
// never saved or sent. Only the tracking library and model are downloaded.
const LIBRARY = 'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@1.5.0';
const MODEL =
  'https://storage.googleapis.com/mediapipe-models/pose_landmarker/' +
  'pose_landmarker_lite/float16/1/pose_landmarker_lite.task';

let tracker;
let session = 0;
let stream;

async function loadTracker() {
  const vision = await import(`${LIBRARY}/vision_bundle.mjs`);
  const files = await vision.FilesetResolver.forVisionTasks(`${LIBRARY}/wasm`);
  const create = (delegate) =>
    vision.PoseLandmarker.createFromOptions(files, {
      baseOptions: { modelAssetPath: MODEL, delegate },
      runningMode: 'VIDEO',
      numPoses: 1,
    });
  return create('GPU').catch(() => create('CPU'));
}

function drawLines(context, points, width, height) {
  context.clearRect(0, 0, width, height);
  if (!points) return;
  const middle = (...ids) => [
    ids.reduce((sum, i) => sum + points[i].x, 0) / ids.length,
    ids.reduce((sum, i) => sum + points[i].y, 0) / ids.length,
  ];
  const seen = (...ids) => ids.every((i) => points[i].visibility > 0.5);
  context.strokeStyle = '#8cbbff';
  context.lineWidth = Math.max(3, width / 160);
  context.lineCap = 'round';
  for (const [from, to] of [[[8], [7]], [[12], [11]], [[9, 10], [16, 18, 20]]]) {
    if (!seen(...from, ...to)) continue;
    const [a, b] = [middle(...from), middle(...to)];
    context.beginPath();
    context.moveTo(a[0] * width, a[1] * height);
    context.lineTo(b[0] * width, b[1] * height);
    context.stroke();
  }
}

function stop() {
  session++;
  stream?.getTracks().forEach((track) => track.stop());
  stream = undefined;
}

async function start(host, onFrame) {
  stop();
  const mine = session;
  const camera = await navigator.mediaDevices.getUserMedia({
    audio: false,
    video: { facingMode: 'user', width: { ideal: 640 }, height: { ideal: 480 } },
  });
  if (mine !== session) return camera.getTracks().forEach((t) => t.stop());
  stream = camera;

  const video = document.createElement('video');
  const canvas = document.createElement('canvas');
  for (const element of [video, canvas]) {
    // Mirrored for the player only; measurements use the true image.
    element.style.cssText =
      'position:absolute;inset:0;width:100%;height:100%;' +
      'object-fit:contain;transform:scaleX(-1)';
  }
  host.style.position = 'relative';
  host.replaceChildren(video, canvas);
  video.muted = true;
  video.playsInline = true;
  video.srcObject = camera;

  try {
    await video.play();
    tracker ??= loadTracker();
    const pose = await tracker;
    if (mine !== session) return;
    const context = canvas.getContext('2d');
    let last = -1;
    const step = () => {
      if (mine !== session) {
        video.srcObject = null;
        host.replaceChildren();
        return;
      }
      requestAnimationFrame(step);
      const width = video.videoWidth;
      const height = video.videoHeight;
      if (!width || video.currentTime === last) return;
      last = video.currentTime;
      if (canvas.width !== width) canvas.width = width;
      if (canvas.height !== height) canvas.height = height;
      const now = performance.now();
      const points = pose.detectForVideo(video, now).landmarks[0];
      drawLines(context, points, width, height);
      const data = new Float32Array(points ? points.length * 3 : 0);
      points?.forEach((p, i) =>
        data.set([p.x * width, p.y * height, p.visibility ?? 0], i * 3),
      );
      onFrame(data, now / 1000);
    };
    step();
  } catch (error) {
    tracker = undefined;
    if (mine === session) stop();
    host.replaceChildren();
    throw error;
  }
}

window.flutelabPose = { start, stop };
