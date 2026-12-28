// Shrinks a video inside the browser (WebCodecs, through Mediabunny) so it fits under the upload limit.
// Loaded on demand by lib/core/media_compress_web.dart; nothing is sent to a server.
import { ALL_FORMATS, BlobSource, BufferTarget, Conversion, Input, Mp4OutputFormat, Output, Quality } from './vendor/mediabunny.min.mjs';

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
 * Returns an MP4 of at most maxBytes as a Blob, or null when it can't be done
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
    const shrinkAudio = audioRate > 200_000; // otherwise the sound is copied untouched
    const audioBudget = shrinkAudio ? 128_000 : audioRate;

    // Encoders can overshoot on very busy pictures, so aim a little under the limit, then try once more with a smaller picture.
    for (const [aim, pixels] of [[0.88, 1], [0.62, 0.4]]) {
      const bitrate = Math.floor(Math.min((maxBytes * 8 * aim) / duration - audioBudget, 4_000_000));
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
