// Shrinks a video inside the browser (WebCodecs, through Mediabunny) so it fits under the upload limit.
// Loaded on demand by lib/core/media_compress_web.dart; nothing is sent to a server.
import { ALL_FORMATS, BlobSource, BufferTarget, CanvasSink, Conversion, Input, Mp4OutputFormat, Output, Quality } from './vendor/mediabunny.min.mjs';

// 720p at this rate looks good on a phone and is about 4 MB for a 15 second clip.
const TARGET_BITRATE = 2_000_000;

let current = null; // the running conversion
let job = 0;

export function cancel() {
  job++;
  current?.cancel();
}

/** Short side of the picture for a bitrate: fewer pixels look better than blocky ones. */
function shortSideFor(bitrate) {
  if (bitrate >= 1_500_000) return 720;
  if (bitrate >= 800_000) return 540;
  if (bitrate >= 400_000) return 480;
  return 360;
}

/**
 * Returns an MP4 of at most maxBytes as a Blob (the same file when it is already small), or null when it can't be done
 * (cancelled, no WebCodecs, unreadable format, or far too long for the size).
 */
export async function compress(file, maxBytes, onProgress) {
  const mine = ++job;
  if (typeof VideoEncoder === 'undefined' || typeof VideoDecoder === 'undefined') return null;
  const input = new Input({ source: new BlobSource(file), formats: ALL_FORMATS });
  try {
    const video = await input.getPrimaryVideoTrack();
    if (!video) return null;
    const audio = await input.getPrimaryAudioTrack();
    const duration = await input.computeDuration();
    const w = await video.getDisplayWidth();
    const h = await video.getDisplayHeight();
    const fps = (await video.computePacketStats(120)).averagePacketRate;
    const audioRate = audio ? (await audio.computePacketStats(200)).averageBitrate : 0;
    const rate = (file.size * 8) / duration;
    if (file.size <= maxBytes && rate <= TARGET_BITRATE * 1.3 && (await video.getCodec()) === 'avc') return file;
    const shrinkAudio = audioRate > 200_000; // otherwise the sound is copied untouched
    const audioBudget = shrinkAudio ? 128_000 : audioRate;

    // Encoders can overshoot on very busy pictures, so aim a little under the limit, then try once more with a smaller picture.
    for (const [aim, pixels] of [[0.88, 1], [0.62, 0.4]]) {
      const bitrate = Math.floor(Math.min((maxBytes * 8 * aim) / duration - audioBudget, TARGET_BITRATE));
      if (!(bitrate >= 150_000)) return null;
      const short = Math.min(shortSideFor(bitrate * pixels), w, h);
      const output = new Output({ format: new Mp4OutputFormat({ fastStart: 'in-memory' }), target: new BufferTarget() });
      const conversion = await Conversion.init({
        input,
        output,
        tracks: 'primary',
        video: {
          ...(w >= h ? { height: short } : { width: short }),
          ...(fps > 35 ? { frameRate: 30 } : {}),
          quality: new Quality({ bitrate }),
          forceTranscode: true,
        },
        audio: shrinkAudio ? { quality: new Quality({ bitrate: 128_000 }), forceTranscode: true } : {},
        showWarnings: false,
      });
      if (mine !== job) return null;
      // Never post a video that silently lost its picture or its sound.
      const kept = conversion.utilizedTracks;
      if (!conversion.isValid || !kept.some((t) => t.type === 'video') || (audio && !kept.some((t) => t.type === 'audio'))) return null;
      conversion.onProgress = (p) => onProgress(p);
      current = conversion;
      await conversion.execute();
      if (mine !== job) return null;
      const buffer = output.target.buffer;
      if (buffer.byteLength <= maxBytes) return new Blob([buffer], { type: 'video/mp4' });
    }
    return null;
  } catch (e) {
    if (mine === job) console.warn('Video compression failed:', e);
    return null;
  } finally {
    if (mine === job) current = null;
    input.dispose();
  }
}

/** A JPEG of the picture near the start of a video, at most 720 px on its short side, or null. */
export async function poster(file) {
  if (typeof VideoDecoder === 'undefined') return null;
  const input = new Input({ source: new BlobSource(file), formats: ALL_FORMATS });
  try {
    const video = await input.getPrimaryVideoTrack();
    if (!video || !(await video.canDecode())) return null;
    const w = await video.getDisplayWidth();
    const h = await video.getDisplayHeight();
    const short = Math.min(720, w, h);
    const sink = new CanvasSink(video, w >= h ? { height: short } : { width: short });
    const start = await video.getFirstTimestamp();
    const frame = (await sink.getCanvas(start + 0.1)) ?? (await sink.getCanvas(start));
    if (!frame) return null;
    const { canvas } = frame;
    if (canvas.convertToBlob) return await canvas.convertToBlob({ type: 'image/jpeg', quality: 0.72 });
    return await new Promise((done) => canvas.toBlob(done, 'image/jpeg', 0.72));
  } catch (e) {
    console.warn('No still picture for this video:', e);
    return null;
  } finally {
    input.dispose();
  }
}
