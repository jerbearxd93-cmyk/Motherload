// Grabs frames from the newer Motherload gameplay video through the tools
// of https://github.com/JCodesMore/youtube-for-ai-agents, so the port can
// be compared with it: the newer shop art, the save device at the surface,
// the radio intercom's print-out and the bonus popups.
import { mkdirSync, writeFileSync } from 'node:fs';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StdioClientTransport } from '@modelcontextprotocol/sdk/client/stdio.js';

const URL = 'https://youtu.be/MoscM3bZldo';
const OUT = 'video-review/newer';

mkdirSync(OUT, { recursive: true });

const transport = new StdioClientTransport({
  command: 'npx',
  args: ['-y', '@jcodesmore/youtube-for-ai-agents'],
});
const client = new Client({ name: 'motherload-frames-newer', version: '1.0.0' });
await client.connect(transport);

// The surface, the shops, the transmissions and the bonus moments, ten at a
// time, which is the tool's limit.
const wanted = [5, 15, 25, 30, 40, 50, 58, 60, 62, 64, 68, 72, 196, 200, 204, 210,
  240, 310, 318, 322, 560, 575, 580, 640, 650, 651, 652, 653, 655, 700, 1040,
  1100, 1125];

let saved = 0;
for (let index = 0; index < wanted.length; index += 10) {
  const times = wanted.slice(index, index + 10);
  const result = await client.callTool({
    name: 'youtube_get_frames',
    arguments: { videoId: URL, times, quality: '720p' },
  });
  let clock = 'unknown';
  for (const item of result.content ?? []) {
    if (item.type === 'text') {
      console.log(item.text);
      const match = String(item.text).match(/^Frame at ([0-9:]+)/);
      if (match) clock = match[1];
    } else if (item.type === 'image' && item.data) {
      const name = `frame_${clock.replace(/:/g, '-')}.jpg`;
      writeFileSync(`${OUT}/${name}`, Buffer.from(item.data, 'base64'));
      saved += 1;
      console.log('saved', name);
    }
  }
}

console.log('Grabbed', saved, 'frames');
await client.close();
