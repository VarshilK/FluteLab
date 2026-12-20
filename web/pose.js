// Body tracking for Angle Check. Video is analysed here, in the browser, and is
// never saved or sent. Only the tracking library and model are downloaded.
import { findFlute } from './flute.js';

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

// The flute's two ends in image pixels, or null when it is not clearly seen in
// playing position.
function locateFlute(video, reader, points, width, height) {
  const clear = (least, ...ids) =>
    ids.every((i) => points[i].visibility > least);
  // The flute often hides the hand, which only says where to look.
  if (!points || !clear(0.5, 9, 10, 11, 12) || !clear(0.2, 18, 20)) return null;
  const middle = (a, b) => [
    ((points[a].x + points[b].x) / 2) * width,
    ((points[a].y + points[b].y) / 2) * height,
  ];
  const mouth = middle(9, 10);
  const hand = middle(18, 20);
  // The right hand must be out to the side and near mouth height.
  const reach = mouth[0] - hand[0];
  const shoulders = Math.abs(points[11].x - points[12].x) * width;
  if (reach < 0.4 * shoulders || Math.abs(hand[1] - mouth[1]) > 1.3 * reach) {
    return null;
  }
  reader.drawImage(video, 0, 0, width, height);
  const rgba = reader.getImageData(0, 0, width, height).data;
  const grey = new Float32Array(width * height);
  for (let i = 0; i < grey.length; i++) {
    grey[i] =
      0.3 * rgba[i * 4] + 0.59 * rgba[i * 4 + 1] + 0.11 * rgba[i * 4 + 2];
  }
  return findFlute(grey, width, height, mouth, hand);
}

function drawLines(context, points, flute, width, height) {
  context.clearRect(0, 0, width, height);
  context.strokeStyle = '#8cbbff';
  context.lineWidth = Math.max(3, width / 160);
  context.lineCap = 'round';
  const line = (a, b) => {
    context.beginPath();
    context.moveTo(a[0], a[1]);
    context.lineTo(b[0], b[1]);
    context.stroke();
  };
  for (const [a, b] of points ? [[8, 7], [12, 11]] : []) {
    if (!(points[a].visibility > 0.5 && points[b].visibility > 0.5)) continue;
    line(
      [points[a].x * width, points[a].y * height],
      [points[b].x * width, points[b].y * height],
    );
  }
  if (flute) line(flute.crown, flute.foot);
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
    const copy = document.createElement('canvas');
    const reader = copy.getContext('2d', { willReadFrequently: true });
    let last = -1;
    let flute = null;
    let searched = 0;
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
      for (const c of [canvas, copy]) {
        if (c.width !== width) c.width = width;
        if (c.height !== height) c.height = height;
      }
      const now = performance.now();
      const points = pose.detectForVideo(video, now).landmarks[0];
      // Ten searches a second is plenty and keeps phones smooth.
      if (!points || now - searched > 95) {
        searched = now;
        flute = locateFlute(video, reader, points, width, height);
      }
      drawLines(context, points, flute, width, height);
      // The body points, then the crown and foot ends of the flute.
      const data = new Float32Array(points ? points.length * 3 + 6 : 0);
      points?.forEach((p, i) =>
        data.set([p.x * width, p.y * height, p.visibility ?? 0], i * 3),
      );
      if (flute) data.set([...flute.crown, 1, ...flute.foot, 1], data.length - 6);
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
